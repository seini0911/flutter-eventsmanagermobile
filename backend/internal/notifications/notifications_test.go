package notifications

import (
	"strings"
	"testing"
)

// Every template must exist in French and English and render with its data.
func TestTemplatesRenderInBothLanguages(t *testing.T) {
	data := map[string]any{"code": "123456", "minutes": 5, "amount": "1 000", "ref": "R1"}
	for name, langs := range Templates() {
		for _, lang := range []string{"fr", "en"} {
			if _, ok := langs[lang]; !ok {
				t.Errorf("%s: missing %s text", name, lang)
				continue
			}
			out, err := Render(name, lang, data)
			if err != nil {
				t.Errorf("%s/%s: %v", name, lang, err)
			}
			if strings.Contains(out, "{{") || strings.Contains(out, "<no value>") {
				t.Errorf("%s/%s rendered with a hole: %q", name, lang, out)
			}
		}
	}
}

func TestRenderRejectsMissingData(t *testing.T) {
	if _, err := Render("auth.otp", "fr", map[string]any{"minutes": 5}); err == nil {
		t.Fatal("expected an error when the code is missing")
	}
}

func TestMask(t *testing.T) {
	if got := Mask("+237690000001"); got != "+2376****0001" {
		t.Fatalf("Mask = %q", got)
	}
}
