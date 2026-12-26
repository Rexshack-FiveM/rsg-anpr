// The display of the reader in a patrol car, and the page with the watch list and the cameras.
const reader = document.getElementById('reader')
const app = document.getElementById('app')
const S = { labels: {}, data: null, recent: [], tab: 'list', busy: false, plate: '', note: '', kind: '', text: '', rows: null, searched: false }

function h(tag, props, ...kids) {
  const el = document.createElement(tag)
  for (const [k, v] of Object.entries(props || {})) {
    if (v === undefined || v === null || v === false) continue
    if (k === 'class') el.className = v
    else if (k.startsWith('on')) el.addEventListener(k.slice(2), v)
    else if (k.includes('-')) el.setAttribute(k, v)
    else el[k] = v
  }
  for (const kid of kids.flat(Infinity)) if (kid !== null && kid !== undefined && kid !== false) el.append(kid)
  return el
}

const NS = 'http://www.w3.org/2000/svg'
const PATHS = { camera: 'M3 7h11l3 3h4v7h-4l-3 3H3zM8.5 10.5a3 3 0 1 0 0 6 3 3 0 0 0 0-6z', close: 'M6 6l12 12M18 6L6 18', lock: 'M6 11h12v9H6zM8.5 11V8a3.5 3.5 0 0 1 7 0v3' }
function icon(name) {
  const svg = document.createElementNS(NS, 'svg')
  svg.setAttribute('viewBox', '0 0 24 24')
  svg.setAttribute('aria-hidden', 'true')
  const path = document.createElementNS(NS, 'path')
  path.setAttribute('d', PATHS[name])
  svg.append(path)
  return svg
}

const list = (x) => (Array.isArray(x) ? x : []) // an empty Lua table can arrive as an object
const t = (key, ...args) => args.reduce((text, a) => text.replace('%s', () => a), S.labels[key] ?? key)
const date = (s) => new Date(s * 1000).toLocaleString([], { dateStyle: 'medium', timeStyle: 'short' })
const plateTag = (text) => h('span', { class: 'plate' }, text || '– – –')

/* reader */
function drawReader(d) {
  reader.className = ['top', 'left', 'right', 'bottom'].includes(d.position) ? d.position : 'top'
  reader.replaceChildren(
    h('div', { class: 'bar' }, icon('camera'), h('b', {}, d.title), d.locked ? h('span', { class: 'lock' }, icon('lock'), d.locked) : null),
    ...list(d.rows).map((r) => h('div', { class: r.hit ? 'side hit' : 'side' },
      h('span', { class: 'where' }, r.label), plateTag(r.plate),
      h('div', { class: 'what' }, h('b', {}, r.car || ''), h('span', {}, r.hit ? '! ' + r.text : r.text || '')))))
}

/* page */
async function post(name, data = {}) {
  try {
    const res = await fetch(`https://${GetParentResourceName()}/${name}`, { method: 'POST', body: JSON.stringify(data) })
    return (await res.json()) || { ok: false, err: 'err_generic' }
  } catch {
    return { ok: false, err: 'err_generic' }
  }
}

function toast(text, good) {
  app.querySelector('.toast')?.remove()
  const el = h('div', { class: good ? 'toast good' : 'toast', role: 'alert' }, text)
  app.append(el)
  setTimeout(() => el.remove(), 3500)
}

// One request at a time. Returns the answer, or null after showing what went wrong.
async function ask(name, data) {
  if (S.busy) return null
  S.busy = true
  draw()
  const res = await post(name, data)
  S.busy = false
  draw()
  if (res.ok) return res
  toast(t(res.err || 'err_generic', ...(res.arg === undefined ? [] : [res.arg])))
  return null
}

const typing = { onfocus: () => post('typing', { on: true }), onblur: () => post('typing', { on: false }) }
const button = (cls, text, onclick, disabled) => h('button', { class: ('btn ' + cls).trim(), onclick, disabled: disabled || S.busy }, text)
const kindName = (k) => t('kind_' + k)
const chip = (k) => h('span', { class: 'chip bad' }, '! ' + kindName(k))

function input(key, label, maxLength, enter) {
  const el = h('input', { type: 'text', maxLength, placeholder: label, 'aria-label': label, value: S[key], oninput: () => { S[key] = el.value }, ...typing,
    onkeydown: (e) => { if (e.key === 'Enter') enter() } })
  return el
}

async function change(name, data) {
  const res = await ask(name, data)
  if (!res) return
  S.data = res
  if (name === 'add') Object.assign(S, { plate: '', note: '' })
  draw()
  toast(t('done'), true)
}
const add = () => change('add', { plate: S.plate, kind: S.kind, note: S.note })

async function search(text) {
  const res = await ask('passes', { text })
  if (!res) return
  Object.assign(S, { rows: list(res.rows), searched: res.searched })
  draw()
}

function listPage() {
  const side = !S.data.edit ? [h('p', { class: 'empty' }, t('err_grade'))] : [h('h3', {}, t('new_entry')), input('plate', t('plate'), 12, add)]
  if (S.data.edit) {
    if (S.recent.length) side.push(h('h3', {}, t('recent')), h('div', { class: 'recent' }, S.recent.map((r) => h('button', { class: 'pick', title: r.car || r.plate, onclick: () => { S.plate = r.plate; draw() } }, plateTag(r.plate)))))
    side.push(h('h3', {}, t('why')), ...list(S.data.kinds).map((k) => h('button', { class: 'kind', 'aria-pressed': String(S.kind === k), onclick: () => { S.kind = k; draw() } }, kindName(k))),
      input('note', t('note'), S.data.noteLength, add), button('go', t('add'), add))
  }
  const rows = list(S.data.list).map((e) => h('div', { class: 'row' }, plateTag(e.shown),
    h('div', { class: 'name' }, chip(e.kind), e.note ? h('div', { class: 'note' }, e.note) : null, h('small', {}, `${date(e.created)} · ${e.auto ? t('automatic') : e.officer}`)),
    button('', t('seen'), () => { S.tab = 'seen'; S.text = e.shown; search(e.shown) }),
    S.data.edit ? button('', t('remove'), () => change('remove', { plate: e.plate })) : null))
  return [side, [h('h3', {}, t('tab_list')), h('p', { class: 'help' }, t('list_help')), ...(rows.length ? rows : [h('p', { class: 'empty' }, t('list_empty'))])]]
}

function seenPage() {
  const side = [h('h3', {}, t('search')), input('text', t('plate'), 12, () => search(S.text)), button('go', t('search'), () => search(S.text)),
    button('', t('latest_hits'), () => { S.text = ''; search('') }), h('p', { class: 'help' }, t('seen_help', S.data.letters, S.data.hours))]
  const rows = list(S.rows).map((r) => h('div', { class: 'row' }, plateTag(r.shown),
    h('div', { class: 'name' }, h('b', {}, r.label), ' ', r.hit ? chip(r.hit) : null, h('div', { class: 'note' }, [r.car, t('dir_' + r.dir)].filter(Boolean).join(' · ')), h('small', {}, date(r.created))),
    r.x !== undefined && r.x !== null ? button('', t('map'), async () => { const res = await post('map', { x: r.x, y: r.y }); if (res.ok) toast(t('marked'), true) }) : null))
  return [side, [h('h3', {}, t(S.searched ? 'results' : 'latest_hits')), ...(rows.length ? rows : [h('p', { class: 'empty' }, S.rows ? t('nothing') : '')])]]
}

function draw() {
  if (!S.data) return
  const scroll = [...app.querySelectorAll('.left, .view')].map((el) => el.scrollTop)
  const [side, view] = S.tab === 'list' ? listPage() : seenPage()
  app.replaceChildren(
    h('div', { class: 'head' }, h('div', { class: 'logo' }, icon('camera')), h('h2', {}, t('title')),
      h('div', { class: 'tabs' }, [['list', 'tab_list'], ['seen', 'tab_seen']].map(([id, key]) => h('button', { class: S.tab === id ? 'tab on' : 'tab', 'aria-current': S.tab === id ? 'page' : null, onclick: () => {
        S.tab = id
        draw()
        if (id === 'seen' && !S.rows) search('')
      } }, t(key)))),
      h('button', { class: 'x', title: t('close'), 'aria-label': t('close'), onclick: () => post('close') }, icon('close'))),
    h('div', { class: 'body' }, h('div', { class: 'left' }, side), h('div', { class: 'view' }, view)))
  app.querySelectorAll('.left, .view').forEach((el, i) => { el.scrollTop = scroll[i] || 0 })
}

window.addEventListener('message', ({ data }) => {
  if (data.action === 'reader') { if (data.visible) drawReader(data); reader.hidden = !data.visible }
  if (data.action === 'close') app.hidden = true
  if (data.action === 'open') {
    Object.assign(S, { labels: data.labels, data: data.data, recent: list(data.recent), tab: 'list', busy: false, plate: '', note: '', kind: list(data.data.kinds)[0] || '', text: '', rows: null, searched: false })
    draw()
    app.hidden = false
  }
})
window.addEventListener('keydown', (e) => { if (e.key === 'Escape' && !app.hidden) post('close') })
post('ready')
