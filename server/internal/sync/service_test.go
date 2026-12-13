package syncsvc

import "testing"

func TestSyncMergeDedupAndDelete(t *testing.T) {
	svc := NewService()
	p1 := svc.MergeAndSave(1, ChildSyncProfile{
		ChildNickname: "乐乐",
		AgeGroup:      "6-8",
		ConsentGiven:  true,
		Stars:         27,
		Ledger: []LedgerEntry{
			{DedupKey: "hw_L1_02", Source: "作业", Delta: 5, Balance: 20},
		},
	})
	if p1.AgeGroup != "6-8" || len(p1.Ledger) != 1 || p1.Stars != 27 {
		t.Fatalf("unexpected initial sync profile: %+v", p1)
	}

	p2 := svc.MergeAndSave(1, ChildSyncProfile{
		AgeGroup: "9-12",
		Stars:    28,
		Ledger: []LedgerEntry{
			{DedupKey: "hw_L1_02", Source: "作业", Delta: 5, Balance: 20},
			{DedupKey: "review_2026-12-13", Source: "每日复习", Delta: 1, Balance: 28},
		},
	})
	if len(p2.Ledger) != 2 || p2.AgeGroup != "9-12" || p2.Stars != 28 {
		t.Fatalf("expected deduped ledger len=2 and stars=28, got %+v", p2)
	}

	svc.DeleteChildData(1)
	after := svc.GetProfile(1)
	if after.ConsentGiven || len(after.Ledger) != 0 {
		t.Fatalf("expected child data deleted, got %+v", after)
	}
}
