package main

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"
)

func TestResponseCounters(t *testing.T) {
	recorder := httptest.NewRecorder()
	m := &responseMetrics{ResponseWriter: recorder}
	m.WriteHeader(502)
	_, err := m.Write([]byte("test"))
	if err != nil || recorder.Code != 502 || recorder.Body.String() != "test" {
		t.Fatal("forwarding changed")
	}
	if err := http.NewResponseController(m).Flush(); err != nil || !recorder.Flushed {
		t.Fatal("flushing changed")
	}
	event := hostEvent("shop.example.org", "10.1.2.3:8000", m, time.Now().Add(-1*time.Second))
	if event.Bytes != 4 || event.Status != 502 || event.Ms < 1000 || event.Visitor != nil {
		t.Fatal(event)
	}
	raw, err := json.Marshal(event)
	if err != nil || !strings.Contains(string(raw), `"visitor":null`) || strings.Contains(string(raw), "test") {
		t.Fatal(string(raw))
	}
}
func TestBoundedBuffer(t *testing.T) {
	defer func() {
		for len(traffic) > 0 {
			<-traffic
		}
	}()
	for i := 0; i < 1000; i++ {
		enqueue(trafficEvent{Status: 200})
	}
	if len(traffic) != cap(traffic) {
		t.Fatal(len(traffic))
	}
}
