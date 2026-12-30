package main

import (
	"bytes"
	"encoding/json"
	"net/http"
	"time"
)

// TLS pass-through strips the PROXY header. Never count loopback as a
// visitor or use untrusted client-supplied forwarding headers.
type trafficEvent struct {
	Host    string  `json:"host"`
	Backend string  `json:"backend"`
	At      int64   `json:"at"`
	Status  int     `json:"status"`
	Bytes   int64   `json:"bytes"`
	Ms      int64   `json:"ms"`
	Visitor *string `json:"visitor"`
}
type responseMetrics struct {
	http.ResponseWriter
	status int
	bytes  int64
}

func (m *responseMetrics) Unwrap() http.ResponseWriter { return m.ResponseWriter }
func (m *responseMetrics) WriteHeader(status int) {
	if status >= 200 && m.status == 0 {
		m.status = status
	}
	m.ResponseWriter.WriteHeader(status)
}
func (m *responseMetrics) Write(data []byte) (int, error) {
	if m.status == 0 {
		m.status = http.StatusOK
	}
	n, err := m.ResponseWriter.Write(data)
	m.bytes += int64(n)
	return n, err
}
func hostEvent(host, backend string, m *responseMetrics, start time.Time) trafficEvent {
	end := time.Now()
	return trafficEvent{Host: host, Backend: backend, At: end.UnixMilli(), Status: m.status, Bytes: m.bytes, Ms: end.Sub(start).Milliseconds()}
}

var traffic = make(chan trafficEvent, 500)

func enqueue(event trafficEvent) {
	if event.Status < 100 || event.Status > 599 || event.Ms > 86400000 {
		return
	}
	select {
	case traffic <- event:
	default:
	}
}
func sendTraffic(token string) {
	client := http.Client{Timeout: 1500 * time.Millisecond, CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse }}
	tick := time.NewTicker(time.Second)
	defer tick.Stop()
	for range tick.C {
		for batch := 0; batch < 5 && len(traffic) > 0; batch++ {
			events := make([]trafficEvent, 0, 100)
			for len(events) < 100 && len(traffic) > 0 {
				events = append(events, <-traffic)
			}
			data, err := json.Marshal(events)
			if err != nil {
				continue
			}
			req, err := http.NewRequest(http.MethodPost, "http://127.0.0.1:3001/api/vms/internal/application-traffic", bytes.NewReader(data))
			if err != nil {
				continue
			}
			req.Header.Set("Content-Type", "application/json")
			req.Header.Set("Authorization", "Bearer "+token)
			res, err := client.Do(req)
			if err != nil {
				break
			}
			res.Body.Close()
			if res.StatusCode != http.StatusNoContent {
				break
			}
		}
	}
}
