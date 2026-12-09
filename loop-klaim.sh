#!/usr/bin/env bash
# Loop POST klaim faucet FLOP Testnet (jalur agent).
# Berfungsi sama di Termux (HP Android) maupun terminal laptop (bash/zsh).
#
# Cara pakai:
#   1. Isi PAYLOAD di bawah dengan alamat, nonce, dan signature milikmu
#      (lihat README.md Langkah 1-3).
#   2. Jalankan:  bash loop-klaim.sh
#   3. Hentikan:  Volume Down + C (Termux) atau Ctrl + C (laptop).
#
# Payload ini idempoten: address+nonce yang sama tidak pernah membayar
# dua kali, jadi aman di-POST berulang sampai grant masuk.
# Respons 503 (antrean penuh) dan 429 (cooldown IP) BUKAN hasil final —
# biarkan loop berjalan. Keberhasilan diverifikasi dari saldo onchain
# (naik tepat +10 FLOP), bukan dari layar loop ini.

PAYLOAD='{"address":"<ALAMAT_WALLET>","nonce":"<NONCE>","signature":"0x<SIGNATURE>"}'

while true; do
  echo "=== $(date '+%H:%M:%S') ==="
  curl -s -X POST https://faucet.flop.network/v1/testnet/agent-claims \
    -H 'content-type: application/json' \
    -d "$PAYLOAD"
  echo
  sleep 60
done
