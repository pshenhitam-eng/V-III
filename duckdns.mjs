#!/usr/bin/env node
// CLI DuckDNS: kelola subdomain gratis *.duckdns.org.
//
// Catatan: pembuatan subdomain tetap lewat web (login OAuth di duckdns.org).
// API resmi DuckDNS hanya untuk update IP, jadi CLI ini membantu bagian itu
// plus cek status dan penyimpanan token.

import { existsSync, readFileSync, writeFileSync } from "node:fs"
import { dirname, resolve } from "node:path"
import { fileURLToPath } from "node:url"
import { resolve4 } from "node:dns/promises"

const DIR = dirname(fileURLToPath(import.meta.url))
const ENV_PATH = resolve(DIR, ".env")
const BASE = "https://www.duckdns.org"
const [, , cmd = "help", ...args] = process.argv

function loadEnv() {
  if (!existsSync(ENV_PATH)) return
  for (const line of readFileSync(ENV_PATH, "utf8").split("\n")) {
    const match = line.match(/^\s*([A-Z_][A-Z0-9_]*)\s*=\s*(.*?)\s*$/)
    if (match && !(match[1] in process.env)) {
      process.env[match[1]] = match[2].replace(/^["']|["']$/g, "")
    }
  }
}

function saveEnv(values) {
  const current = existsSync(ENV_PATH) ? readFileSync(ENV_PATH, "utf8") : ""
  const lines = current.split("\n").filter(Boolean)
  for (const [key, value] of Object.entries(values)) {
    const index = lines.findIndex((line) => line.startsWith(`${key}=`))
    const entry = `${key}=${value}`
    if (index >= 0) lines[index] = entry
    else lines.push(entry)
  }
  writeFileSync(ENV_PATH, lines.join("\n") + "\n")
}

function required(name) {
  const value = process.env[name]
  if (!value) {
    throw new Error(`${name} belum diisi. Jalankan: node duckdns.mjs set <subdomain> <token>`)
  }
  return value
}

async function publicIP() {
  const res = await fetch("https://api.ipify.org")
  return (await res.text()).trim()
}

async function resolveDomain(host) {
  try {
    return await resolve4(host)
  } catch {
    return []
  }
}

async function updateIP(ip) {
  const domain = required("DUCKDNS_DOMAIN")
  const token = required("DUCKDNS_TOKEN")
  const target = ip || (await publicIP())
  const url = `${BASE}/update?domains=${encodeURIComponent(domain)}&token=${encodeURIComponent(token)}&ip=${encodeURIComponent(target)}`
  const res = await fetch(url)
  const text = (await res.text()).trim()
  return { domain, target, text }
}

function help() {
  console.log(`duckdns.mjs — CLI DuckDNS

Perintah:
  claim <subdomain>        Cek ketersediaan + instruksi pendaftaran
  set <subdomain> <token>   Simpan konfigurasi ke .env
  update [ip]              Update IP (default: IP publik saat ini)
  status                   Cek DNS, IP publik, dan kecocokan
  watch [detik]            Update berulang (default 300 detik)
  help                     Bantuan ini

Contoh:
  node duckdns.mjs claim tomivier
  node duckdns.mjs set tomivier abc123-token
  node duckdns.mjs update
  node duckdns.mjs status`)
}

async function main() {
  loadEnv()

  switch (cmd) {
    case "help":
      return help()

    case "claim": {
      const sub = args[0]
      if (!sub) throw new Error("Pakai: node duckdns.mjs claim <subdomain>")
      const host = `${sub}.duckdns.org`
      const ips = await resolveDomain(host)
      console.log(ips.length ? `${host} sudah terdaftar -> ${ips.join(", ")}` : `${host} belum terdaftar (mungkin tersedia)`)
      console.log(`
Langkah pendaftaran (gratis, butuh login):
  1. Buka ${BASE} dan login (GitHub/Google/Twitter).
  2. Buat subdomain "${sub}".
  3. Salin token dari halaman tersebut, lalu jalankan:
       node duckdns.mjs set ${sub} <token>
  4. Aktifkan IP:
       node duckdns.mjs update`)
      return
    }

    case "set": {
      const [sub, token] = args
      if (!sub || !token) throw new Error("Pakai: node duckdns.mjs set <subdomain> <token>")
      saveEnv({ DUCKDNS_DOMAIN: sub, DUCKDNS_TOKEN: token })
      console.log(`Tersimpan di ${ENV_PATH}: DUCKDNS_DOMAIN=${sub}, DUCKDNS_TOKEN=***`)
      return
    }

    case "update": {
      const result = await updateIP(args[0])
      console.log(`${result.domain}.duckdns.org -> ${result.target}: ${result.text}`)
      if (result.text !== "OK") process.exitCode = 1
      return
    }

    case "status": {
      const domain = required("DUCKDNS_DOMAIN")
      const host = `${domain}.duckdns.org`
      const [ips, ip] = await Promise.all([resolveDomain(host), publicIP()])
      console.log(`Domain   : ${host}`)
      console.log(`DNS      : ${ips.length ? ips.join(", ") : "belum terdaftar"}`)
      console.log(`IP publik: ${ip}`)
      console.log(`Cocok    : ${ips.includes(ip) ? "ya" : "tidak"}`)
      return
    }

    case "watch": {
      const interval = Number(args[0] || 300) * 1000
      const configured = Boolean(process.env.DUCKDNS_DOMAIN && process.env.DUCKDNS_TOKEN)
      if (!configured) {
        console.log(`[${new Date().toISOString()}] Menunggu konfigurasi DuckDNS. Jalankan: node duckdns.mjs set <subdomain> <token>`)
      }
      for (;;) {
        try {
          if (configured) {
            const result = await updateIP()
            console.log(`[${new Date().toISOString()}] ${result.domain}.duckdns.org -> ${result.target}: ${result.text}`)
          }
        } catch (err) {
          console.error(`[${new Date().toISOString()}] ${err.message}`)
        }
        await new Promise((r) => setTimeout(r, interval))
      }
    }

    default:
      throw new Error(`Perintah tidak dikenal: ${cmd}. Jalankan 'node duckdns.mjs help'.`)
  }
}

main().catch((err) => {
  console.error("ERROR:", err?.message || err)
  process.exit(1)
})
