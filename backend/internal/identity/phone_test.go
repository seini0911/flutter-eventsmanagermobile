package identity

import "testing"

func TestNormalizePhone(t *testing.T) {
	ok := map[string]string{
		"690000001":          "+237690000001",
		"6 90 00 00 01":      "+237690000001",
		"6-90-00-00-01":      "+237690000001",
		"237690000001":       "+237690000001",
		"+237 690 000 001":   "+237690000001",
		"00237690000001":     "+237690000001",
		"222123456":          "+237222123456", // fixed line
		"+33 6 12 34 56 78":  "+33612345678",  // diaspora organiser
		" +1 (415) 555-0100": "+14155550100",
	}
	for in, want := range ok {
		got, err := NormalizePhone(in)
		if err != nil || got != want {
			t.Errorf("NormalizePhone(%q) = %q, %v; want %q", in, got, err, want)
		}
	}
	bad := []string{"", "12345", "590000001", "+237590000001", "+23769000000", "+2376900000011",
		"0690000001", "+0123456789", "69000000a", "+33abc", "++237690000001"}
	for _, in := range bad {
		if got, err := NormalizePhone(in); err == nil {
			t.Errorf("NormalizePhone(%q) = %q; want an error", in, got)
		}
	}
}
