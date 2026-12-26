# Contributing to LUMIN (流明)

Thank you for helping build a fast, local-first, beautifully restrained open-source photo gallery!

## Development Setup

```bash
# Backend
cargo test
cargo run

# Frontend (in another terminal)
cd ui
npm install
npm run dev
```

The Vite dev server runs on `http://localhost:5178` and proxies `/api` to the Rust server on `http://127.0.0.1:2290`.

## Guidelines

1. Keep the UI strictly monochrome, lightweight, and proportional across desktop and mobile.
2. Never add mandatory cloud accounts or break local-first offline usability.
3. Run `cargo test` and `npm run build` before opening a Pull Request.
4. Keep modules small and strongly typed (avoid monolithic files).
