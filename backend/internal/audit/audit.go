// Package audit writes the append-only, hash-chained audit log.
//
// Each entry stores prev_hash (the previous entry's hash) and
// hash = sha256(prev_hash || audit_payload(entry)). Changing or removing any
// entry breaks every hash after it, which Verify detects. The database also
// rejects UPDATE and DELETE on the table.
package audit

import (
	"context"
	"encoding/json"
	"fmt"
	"time"

	"github.com/jackc/pgx/v5"
)

// Entry is one sensitive action. Use stable dotted action names, e.g.
// "auth.signed_in", "tenant.created", "config.published", "payment.succeeded".
type Entry struct {
	TenantID    string // empty for platform-level actions
	ActorUserID string // empty for system actions (jobs, webhooks)
	Action      string
	SubjectType string
	SubjectID   string
	Data        map[string]any
	IP          string
}

// Append writes e inside tx. Call it in the same transaction as the change it
// records, so the change and its audit entry commit or roll back together.
func Append(ctx context.Context, tx pgx.Tx, e Entry) error {
	if e.Action == "" {
		return fmt.Errorf("audit: empty action")
	}
	data := e.Data
	if data == nil {
		data = map[string]any{}
	}
	raw, err := json.Marshal(data)
	if err != nil {
		return fmt.Errorf("audit: data: %w", err)
	}
	// One writer at a time keeps the chain linear; the lock ends with the transaction.
	if _, err := tx.Exec(ctx, "SELECT pg_advisory_xact_lock(hashtext('audit_log'))"); err != nil {
		return err
	}
	// The hash is computed in the INSERT itself (the table forbids UPDATE), over
	// the same values audit_payload will read back from the stored row.
	_, err = tx.Exec(ctx, `
		WITH prev AS (
			SELECT coalesce((SELECT hash FROM audit_log ORDER BY seq DESC LIMIT 1),
			                decode(repeat('00', 32), 'hex')) AS h
		), row AS (
			SELECT nextval(pg_get_serial_sequence('audit_log', 'seq')) AS seq
		), v AS (
			SELECT row.seq, nullif($1, '')::uuid AS tenant_id, nullif($2, '')::uuid AS actor,
			       $3::text AS action, $4::text AS st, $5::text AS sid, $6::jsonb AS data,
			       $7::text AS ip, $8::timestamptz AS at, prev.h AS prev_hash
			FROM row, prev
		)
		INSERT INTO audit_log (seq, tenant_id, actor_user_id, action, subject_type, subject_id, data, ip, created_at, prev_hash, hash)
		SELECT v.seq, v.tenant_id, v.actor, v.action, v.st, v.sid, v.data, v.ip, v.at, v.prev_hash,
		       sha256(v.prev_hash || audit_payload(ROW(v.seq, v.tenant_id, v.actor, v.action, v.st, v.sid, v.data, v.ip, v.at, v.prev_hash, ''::bytea)::audit_log))
		FROM v`,
		e.TenantID, e.ActorUserID, e.Action, e.SubjectType, e.SubjectID, string(raw), e.IP,
		time.Now().UTC().Truncate(time.Microsecond))
	return err
}

// Verify walks the whole chain and returns the sequence number of the first
// broken entry, or 0 if the chain is intact.
func Verify(ctx context.Context, tx pgx.Tx) (firstBroken int64, err error) {
	err = tx.QueryRow(ctx, `
		SELECT coalesce(min(seq), 0) FROM (
			SELECT a.seq,
			       a.prev_hash = coalesce(lag(a.hash) OVER (ORDER BY a.seq), decode(repeat('00', 32), 'hex')) AS link_ok,
			       a.hash = sha256(a.prev_hash || audit_payload(a)) AS hash_ok
			FROM audit_log a
		) c WHERE NOT (link_ok AND hash_ok)`).Scan(&firstBroken)
	return firstBroken, err
}

// Record is an audit entry as read back.
type Record struct {
	Seq         int64          `json:"seq"`
	TenantID    *string        `json:"tenant_id"`
	ActorUserID *string        `json:"actor_user_id"`
	Action      string         `json:"action"`
	SubjectType string         `json:"subject_type"`
	SubjectID   string         `json:"subject_id"`
	Data        map[string]any `json:"data"`
	CreatedAt   time.Time      `json:"created_at"`
}

// List returns the newest entries, for one tenant or (tenantID == "") platform-wide.
func List(ctx context.Context, tx pgx.Tx, tenantID string, beforeSeq int64, limit int) ([]Record, error) {
	if limit <= 0 || limit > 200 {
		limit = 50
	}
	if beforeSeq <= 0 {
		beforeSeq = 1<<63 - 1
	}
	rows, err := tx.Query(ctx, `
		SELECT seq, tenant_id::text, actor_user_id::text, action, subject_type, subject_id, data, created_at
		FROM audit_log
		WHERE ($1 = '' OR tenant_id = nullif($1, '')::uuid) AND seq < $2
		ORDER BY seq DESC LIMIT $3`, tenantID, beforeSeq, limit)
	if err != nil {
		return nil, err
	}
	return pgx.CollectRows(rows, func(r pgx.CollectableRow) (Record, error) {
		var rec Record
		err := r.Scan(&rec.Seq, &rec.TenantID, &rec.ActorUserID, &rec.Action, &rec.SubjectType, &rec.SubjectID, &rec.Data, &rec.CreatedAt)
		return rec, err
	})
}
