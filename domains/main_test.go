package main

import (
	"net/http/httptest"
	"testing"
	"time"
)

func TestScope(t *testing.T) {
	s := index([]route{{"http", "10.5.1.2", "shop.hanasand.com", 3000, []string{"shop.example.org", "identity.hanasand.com", "hanasand.com", "co.uk"}}, {"tls", "10.1.1.2", "demo.hanasand.com", 8443, []string{"wrong.example.com"}}, {"http", "127.0.0.1", "test.hanasand.com", 1234, []string{"local.example.org"}}})
	if len(s) != 1 || s["shop.example.org"] != "10.5.1.2:3000" {
		t.Fatal(s)
	}
	current.Store(&snapshot{s, time.Now().Add(time.Minute)})
	r := httptest.NewRequest("GET", "https://shop.example.org/", nil)
	r.TLS.ServerName = "wrong.example.com"
	w := httptest.NewRecorder()
	serve(w, r)
	if w.Code != 421 {
		t.Fatal(w.Code)
	}
	current.Store(&snapshot{s, time.Now().Add(-time.Minute)})
	if lookup("shop.example.org") != "" {
		t.Fatal("stale routing")
	}
}
