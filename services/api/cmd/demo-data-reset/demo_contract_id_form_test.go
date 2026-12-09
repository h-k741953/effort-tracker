package main

// 検証対象: docs/specs/engineer-contract-provisioning.md AC-8（8-1〜8-3。検査の単位は AC-4-5）。
//
// デモの契約の識別子は、いずれも「64 文字の 0-9 a-f だけからなる形」に当たらない。
// これにより、ログインした技術者の契約の識別子（同 1-13。SHA-256 の小文字の16進 64 文字）と
// 衝突しない（Q-5 (a)）。
//
// 8-2 の陽性対照: 判定が常に「当たらない」を返しても緑になる形にしないため、
// 64 文字の 0-9 a-f の値（1-a の識別子。出所は NIST/FIPS 180-2 付録 B.1 の SHA-256("abc")）が
// 同じ判定で「当たる」と出ることを併せて確かめる。

import (
	"regexp"
	"testing"
)

// provisionedIDForm は 1-13 の識別子の形（64 文字の小文字の 0-9 a-f）。
var provisionedIDForm = regexp.MustCompile(`^[0-9a-f]{64}$`)

func matchesProvisionedIDForm(id string) bool { return provisionedIDForm.MatchString(id) }

// TestProvisionedIDFormJudgement_PositiveControl は 8-2 の陽性対照（判定が機能していること）。
func TestProvisionedIDFormJudgement_PositiveControl(t *testing.T) {
	tests := []struct {
		name string
		id   string
		want bool
	}{
		{name: "1-a の識別子は当たる", id: "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad", want: true},
		{name: "63 文字は当たらない", id: "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015a", want: false},
		{name: "65 文字は当たらない", id: "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad0", want: false},
		{name: "大文字を含むものは当たらない", id: "BA7816BF8F01CFEA414140DE5DAE2223B00361A396177A9CB410FF61F20015AD", want: false},
		{name: "UUID の形は当たらない", id: "00000000-0000-4000-8000-0000000000a1", want: false},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := matchesProvisionedIDForm(tt.id); got != tt.want {
				t.Errorf("matchesProvisionedIDForm(%q) = %v, want %v", tt.id, got, tt.want)
			}
		})
	}
}

// TestDemoContractIDs_DoNotMatchProvisionedIDForm は 8-1・8-2（デモの各契約の識別子が当たらない）を検証する。
// 識別子は組み立て（buildDemoData）が返す契約から読み、0 件を「当たらない」とみなさない。
func TestDemoContractIDs_DoNotMatchProvisionedIDForm(t *testing.T) {
	contracts, _ := mustBuild(t, mustResetDate(t, 2026, 10, 29))
	if len(contracts) == 0 {
		t.Fatalf("組み立てた契約が 0 件（検査の対象が空）")
	}
	for _, c := range contracts {
		id := c.ID.String()
		if matchesProvisionedIDForm(id) {
			t.Errorf("デモの契約 %q の識別子 %q が 64 文字の 0-9 a-f の形に当たる（8-1。利用者の契約の識別子と衝突しうる）", c.DisplayName, id)
		}
	}
	// 定数側（リセット用 Lambda の内側の1箇所に持つ値＝demo-data-reset.md AC-6-4）も同様に。
	for _, id := range []string{demoContractIDA, demoContractIDB} {
		if matchesProvisionedIDForm(id) {
			t.Errorf("デモの契約の識別子の定数 %q が 64 文字の 0-9 a-f の形に当たる（8-1）", id)
		}
	}
}
