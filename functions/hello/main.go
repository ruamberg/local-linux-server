// hello — answers "hello world", records each visit in Postgres, logs one line
// per request to stdout (shipped to Postgres logs.app_logs by Vector).
//
// DB connection comes from libpq-style env vars: PGHOST (node IP, from the
// downward API), PGUSER/PGPASSWORD/PGDATABASE (k8s Secret hello-db).
package main

import (
	"context"
	"fmt"
	"log"
	"net/http"
	"os"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"
)

func main() {
	log.SetOutput(os.Stdout)
	log.SetFlags(0) // containerd already timestamps every line

	port := os.Getenv("PORT")
	if port == "" {
		port = "8080"
	}

	ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
	defer cancel()

	db, err := pgxpool.New(ctx, "") // "" = read PG* env vars
	if err != nil {
		log.Fatalf("db config: %v", err)
	}
	if _, err := db.Exec(ctx, `CREATE TABLE IF NOT EXISTS visits (
		id   bigserial PRIMARY KEY,
		at   timestamptz NOT NULL DEFAULT now(),
		path text NOT NULL)`); err != nil {
		log.Fatalf("db init: %v", err) // crash -> k8s restarts us until Postgres is reachable
	}

	// Readiness probe: ready only while the DB answers. Not counted as a visit.
	http.HandleFunc("/healthz", func(w http.ResponseWriter, r *http.Request) {
		if err := db.Ping(r.Context()); err != nil {
			http.Error(w, "db unreachable", http.StatusServiceUnavailable)
			return
		}
		fmt.Fprintln(w, "ok")
	})

	http.HandleFunc("/", func(w http.ResponseWriter, r *http.Request) {
		var n int64
		err := db.QueryRow(r.Context(),
			`INSERT INTO visits (path) VALUES ($1) RETURNING id`, r.URL.Path).Scan(&n)
		if err != nil {
			log.Printf("level=error msg=%q err=%q", "insert visit", err)
			http.Error(w, "db error", http.StatusInternalServerError)
			return
		}
		log.Printf("level=info msg=visit n=%d path=%s", n, r.URL.Path)
		fmt.Fprintf(w, "hello world — visit #%d\n", n)
	})

	log.Printf("level=info msg=listening port=%s", port)
	log.Fatal(http.ListenAndServe(":"+port, nil))
}
