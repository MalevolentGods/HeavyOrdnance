#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
exec node --input-type=module - "${MG_CONNECT_CHECKOUT:-../../other/mg-connect}" "$@" <<'JS'
import {spawn} from 'node:child_process'
import {once} from 'node:events'
import {randomBytes} from 'node:crypto'
import {resolve} from 'node:path'
import {pathToFileURL} from 'node:url'
import assert from 'node:assert/strict'

const load = name => import(pathToFileURL(resolve(process.argv[2], name)))
const {accounts} = await load('accounts.js')
const {start} = await load('server.js')
let pin
const auth = accounts(':memory:', async (_,code) => {pin = code})
const env = {...process.env}
const urls = env.TEST_RELAY ? env.MG_TURN_URLS?.split(',').filter(Boolean) : []
if (env.TEST_RELAY) assert.ok(urls?.length, 'Set MG_TURN_URLS and MG_TURN_SECRET for relay tests')
const app = start({port:0, accounts:auth, key:randomBytes(32).toString('hex'), turnSecret:env.MG_TURN_SECRET, urls})
try {
  await once(app.http, 'listening')
  const url = '127.0.0.1:' + app.http.address().port
  async function call(action, fields) {
    const response = await fetch('http://' + url + '/account', {
      method:'POST', headers:{'Content-Type':'application/json'},
      body:JSON.stringify({action, email:'host@example.org', ...fields})
    })
    return response.json()
  }
  assert.ok((await call('register')).sent)
  const {session} = await call('register', {code:pin, password:randomBytes(24).toString('hex')})
  const {token} = await call('grant', {session, game:'heavy-ordnance'})
  assert.ok(token, 'MG Connect must support Heavy Ordnance host grants')
  for (const key of ['MG_TURN_SECRET','MG_HOST_SECRET','MG_CONNECT_URL','MG_CONNECT_GRANT']) delete env[key]
  const child = spawn(env.GODOT || 'godot', ['--path','.', '--script','tests/mg_multiplayer.gd', ...process.argv.slice(3)], {
    env:{...env, TEST_HOST_GRANT:token, TEST_SERVICE:'ws://' + url}, stdio:'inherit'
  })
  process.exitCode = (await once(child,'exit'))[0] ?? 1
} finally {
  app.close()
  auth.close()
}
JS
