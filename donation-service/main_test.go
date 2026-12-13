package main

import (
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
)

func TestHealthHandler(t *testing.T) {
	app := &App{}
	rec := httptest.NewRecorder()
	app.HealthHandler(rec, httptest.NewRequest(http.MethodGet, "/health", nil))

	if rec.Code != http.StatusOK {
		t.Fatalf("esperado 200, obtido %d", rec.Code)
	}
	if !strings.Contains(rec.Body.String(), `"status":"ok"`) {
		t.Fatalf("corpo inesperado: %s", rec.Body.String())
	}
}

func TestDonationHandlerInvalidPayload(t *testing.T) {
	app := &App{}
	rec := httptest.NewRecorder()
	req := httptest.NewRequest(http.MethodPost, "/donations", strings.NewReader("{invalido"))
	app.DonationHandler(rec, req)

	if rec.Code != http.StatusBadRequest {
		t.Fatalf("esperado 400, obtido %d", rec.Code)
	}
}

func TestDonationHandlerMethodNotAllowed(t *testing.T) {
	app := &App{}
	rec := httptest.NewRecorder()
	app.DonationHandler(rec, httptest.NewRequest(http.MethodDelete, "/donations", nil))

	if rec.Code != http.StatusMethodNotAllowed {
		t.Fatalf("esperado 405, obtido %d", rec.Code)
	}
}
