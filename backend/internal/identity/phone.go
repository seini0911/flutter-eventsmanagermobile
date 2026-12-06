package identity

import (
	"errors"
	"strings"
)

var ErrInvalidPhone = errors.New("invalid phone number")

// NormalizePhone returns the E.164 form of a phone number.
//
// Cameroon numbers may be typed locally ("6 90 00 00 01", "690000001"),
// with the country code ("237690000001", "00237…", "+237…"). Cameroon numbers
// have 9 digits and start with 6 (mobile) or 2 (fixed). Other countries must
// be given in international form with a leading "+" (diaspora organisers).
func NormalizePhone(raw string) (string, error) {
	s := strings.Map(func(r rune) rune {
		switch r {
		case ' ', '-', '.', '(', ')', ' ':
			return -1
		}
		return r
	}, strings.TrimSpace(raw))
	if strings.HasPrefix(s, "00") {
		s = "+" + s[2:]
	}
	if !strings.HasPrefix(s, "+") {
		switch {
		case len(s) == 9:
			s = "+237" + s
		case len(s) == 12 && strings.HasPrefix(s, "237"):
			s = "+" + s
		default:
			return "", ErrInvalidPhone
		}
	}
	digits := s[1:]
	if len(digits) < 8 || len(digits) > 15 || digits[0] == '0' {
		return "", ErrInvalidPhone
	}
	for _, r := range digits {
		if r < '0' || r > '9' {
			return "", ErrInvalidPhone
		}
	}
	if strings.HasPrefix(digits, "237") {
		local := digits[3:]
		if len(local) != 9 || (local[0] != '6' && local[0] != '2') {
			return "", ErrInvalidPhone
		}
	}
	return s, nil
}
