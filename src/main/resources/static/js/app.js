'use strict';
const $ = (s, r = document) => r.querySelector(s);
const $$ = (s, r = document) => [...r.querySelectorAll(s)];
const esc = s => String(s ?? '').replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const money = n => '₹' + Number(n).toFixed(2).replace(/\.00$/, '');
const state = { me: null, menu: [], flavours: [], cart: new Map(), filter: null, lastOrderId: null, mode: 'login', orders: [] };

/* ---------- glass highlight and card tilt (no animated background) ---------- */
const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;
let pending = null;
function onMove(e) {
  if (!(e.target instanceof Element)) return;
  const b = e.target.closest('.glass-btn');
  if (b) { const r = b.getBoundingClientRect(); b.style.setProperty('--x', ((e.clientX - r.left) / r.width * 100).toFixed(1) + '%'); b.style.setProperty('--y', ((e.clientY - r.top) / r.height * 100).toFixed(1) + '%'); }
  if (reduce) return;
  const t = e.target.closest('.tilt');
  if (t && e.pointerType === 'mouse') {
    const r = t.getBoundingClientRect(), px = (e.clientX - r.left) / r.width, py = (e.clientY - r.top) / r.height;
    t.style.transform = `perspective(800px) rotateX(${((.5 - py) * 9).toFixed(2)}deg) rotateY(${((px - .5) * 11).toFixed(2)}deg)`;
    t.style.setProperty('--gx', (px * 100).toFixed(1) + '%'); t.style.setProperty('--gy', (py * 100).toFixed(1) + '%');
  }
}
addEventListener('pointermove', e => {
  if (pending) { pending = e; return; }
  pending = e;
  requestAnimationFrame(() => { const ev = pending; pending = null; onMove(ev); });
}, { passive: true });
document.addEventListener('pointerout', e => {
  if (!(e.target instanceof Element)) return;
  const t = e.target.closest('.tilt');
  if (t && !t.contains(e.relatedTarget)) t.style.transform = '';
});

/* ---------- helpers ---------- */
let toastTimer;
function toast(msg, bad) { const e = $('#toast'); e.textContent = msg; e.classList.toggle('bad', !!bad); e.classList.add('show'); clearTimeout(toastTimer); toastTimer = setTimeout(() => e.classList.remove('show'), 3600); }
function show(id) { $$('.screen').forEach(s => { s.hidden = s.id !== id; }); scrollTo(0, 0); }
function authError(m) { $('#authErr').textContent = m || ''; }

let csrf = null;
async function fetchToken() { const r = await fetch('/api/auth/csrf', { credentials: 'same-origin' }); const j = await r.json(); csrf = { h: j.headerName, t: j.token }; }
async function api(method, path, body, form) {
  const opts = { method, credentials: 'same-origin', headers: {} };
  if (method !== 'GET') { await fetchToken(); opts.headers[csrf.h] = csrf.t; }
  if (body) { opts.headers['Content-Type'] = 'application/json'; opts.body = JSON.stringify(body); }
  if (form) { opts.headers['Content-Type'] = 'application/x-www-form-urlencoded'; opts.body = new URLSearchParams(form).toString(); }
  const r = await fetch('/api' + path, opts);
  let data = null;
  if ((r.headers.get('content-type') || '').includes('json')) data = await r.json().catch(() => null);
  if (!r.ok) {
    if (r.status === 401 && !path.startsWith('/auth/')) expired();
    const e = new Error((data && data.error) || (r.status === 403 ? 'You are not allowed to do that.' : 'Request failed (' + r.status + ')'));
    e.status = r.status; throw e;
  }
  return data;
}
function expired() { state.me = null; state.cart.clear(); show('auth'); authError('Your session ended. Please sign in again.'); }

/* ---------- auth ---------- */
function setMode(m) {
  state.mode = m;
  $$('[data-mode]').forEach(b => b.classList.toggle('on', b.dataset.mode === m));
  $('#authBtn').textContent = m === 'login' ? 'Sign in' : 'Create account';
  $('#authHint').hidden = m === 'login';
  $('#p').setAttribute('autocomplete', m === 'login' ? 'current-password' : 'new-password');
  authError('');
}
async function enter() {
  state.me = await api('GET', '/auth/me');
  if (state.me.role === 'ADMIN') {
    $('#whoAdmin').textContent = state.me.username; show('admin'); setTab('orders');
    await Promise.all([loadMenu(), loadOrders(false)]);
  } else {
    $('#whoUser').textContent = state.me.username; show('shop');
    await Promise.all([loadMenu(), loadMine()]); renderCart();
  }
}
$('#authForm').addEventListener('submit', async e => {
  e.preventDefault();
  const username = $('#u').value.trim(), password = $('#p').value, btn = $('#authBtn');
  if (!username || !password) return authError('Enter a username and password.');
  btn.disabled = true; authError('');
  try {
    if (state.mode === 'register') await api('POST', '/auth/register', { username, password });
    await api('POST', '/auth/login', null, { username, password });
    $('#p').value = ''; await enter();
  } catch (ex) { authError(ex.message); } finally { btn.disabled = false; }
});
async function logout() { try { await api('POST', '/auth/logout'); } catch (e) { /* ignore */ } state.me = null; state.cart.clear(); state.lastOrderId = null; show('auth'); setMode('login'); }

/* ---------- menu ---------- */
async function loadMenu() {
  [state.menu, state.flavours] = await Promise.all([api('GET', '/icecreams'), api('GET', '/flavours')]);
  state.me.role === 'ADMIN' ? renderAdminMenu() : renderMenu();
}
const chip = (f, clickable) => clickable
  ? `<button type="button" class="chip c${f.id % 4}" data-flt="${esc(f.name)}">${esc(f.name)}</button>`
  : `<span class="chip c${f.id % 4}">${esc(f.name)}</span>`;
function card(i, admin) {
  return `<article class="item glass tilt"><span class="seal">${esc(i.category?.name || 'Menu')}</span><h3>${esc(i.name)}</h3>
    <div class="price">${money(i.price)}</div><div class="chips">${i.flavours.map(f => chip(f, !admin)).join('')}</div>
    <div class="acts">${admin ? `<button class="glass-btn danger" data-delic="${i.id}" data-name="${esc(i.name)}">Delete</button>` : `<button class="glass-btn primary" data-add="${i.id}">Add to cart</button>`}</div></article>`;
}
function renderMenu() {
  const list = state.filter ? state.menu.filter(i => i.flavours.some(f => f.name === state.filter)) : state.menu;
  $('#filterNote').innerHTML = state.filter ? `<span class="pill">${esc(state.filter)}</span> <button class="glass-btn" data-fltclear>Show all</button>` : '';
  $('#menu').innerHTML = list.length ? list.map(i => card(i, false)).join('') : '<p class="empty">Nothing here yet.</p>';
}

/* ---------- cart and orders (user) ---------- */
function renderCart() {
  const items = [...state.cart.values()], n = items.reduce((a, c) => a + c.qty, 0), total = items.reduce((a, c) => a + c.qty * c.price, 0);
  $('#cartN').textContent = n ? `(${n})` : '';
  $('#cart').innerHTML = items.length ? items.map(c => `<div class="line"><b>${esc(c.name)}</b><span class="r">${money(c.qty * c.price)}</span>
    <span class="qty"><button data-qty="${c.id}" data-dir="-1" aria-label="One less ${esc(c.name)}">−</button>${c.qty}<button data-qty="${c.id}" data-dir="1" aria-label="One more ${esc(c.name)}">+</button></span><span></span></div>`).join('') : '<p class="empty">Your cart is empty.</p>';
  $('#cartTotal').textContent = money(total); $('#buy').disabled = !items.length;
}
const orderHtml = (o, small) => `<div class="order ${small ? 'small' : 'glass'}"><div class="ohead"><b>Order #${o.id}</b><span class="st st-${esc(o.status)}">${esc(o.status)}</span></div>
  <small>${esc(new Date(o.createdAt).toLocaleString())}${small ? '' : ' · ' + esc(o.customer)}</small>
  <ul>${o.items.map(i => `<li>${i.quantity} × ${esc(i.name)}</li>`).join('')}</ul><b>${money(o.total)}</b>`;
async function loadMine() { const o = await api('GET', '/orders/mine'); $('#mine').innerHTML = o.length ? (o.some(x => x.status === 'NEW') ? '<p class="hint">You can cancel an order until the kitchen starts preparing it.</p>' : '') + o.map(x => orderHtml(x, true) + (x.status === 'NEW' ? `<button class="glass-btn danger" data-cancel="${x.id}">Cancel order</button>` : '') + '</div>').join('') : '<p class="empty">No orders yet.</p>'; }
async function buy() {
  const items = [...state.cart.values()].map(c => ({ iceCreamId: c.id, quantity: c.qty })); if (!items.length) return;
  $('#buy').disabled = true;
  try { const o = await api('POST', '/orders', { items }); state.cart.clear(); renderCart(); toast(`Order #${o.id} placed. The kitchen has it.`); await loadMine(); }
  catch (e) { toast(e.message, true); renderCart(); }
}

/* ---------- admin ---------- */
function setTab(t) { $$('[data-tab]').forEach(b => b.classList.toggle('on', b.dataset.tab === t)); $('#tabOrders').hidden = t !== 'orders'; $('#tabMenu').hidden = t !== 'menu'; }
async function loadOrders(poll) {
  const o = await api('GET', '/orders'); state.orders = o;
  const max = o.reduce((m, x) => Math.max(m, x.id), 0);
  if (poll && state.lastOrderId !== null && max > state.lastOrderId) { const n = o.find(x => x.id === max); toast(`New order #${max} from ${n.customer}`); }
  state.lastOrderId = max; renderOrders();
}
function renderOrders() {
  const o = state.orders, c = s => o.filter(x => x.status === s).length;
  const done = o.filter(x => x.status === 'DONE').reduce((a, x) => a + Number(x.total), 0);
  $('#stats').innerHTML = [[c('NEW'), 'New'], [c('PREPARING'), 'Preparing'], [c('DONE'), 'Done'], [money(done), 'Revenue (done)']].map(s => `<div class="glass stat"><div class="n">${esc(s[0])}</div>${s[1]}</div>`).join('');
  $('#orders').innerHTML = o.length ? o.map(x => orderHtml(x, false) + (x.status === 'CANCELLED' ? '<p class="empty">Cancelled by the customer.</p></div>' : `<div class="seg" role="group" aria-label="Status of order ${x.id}">${['NEW', 'PREPARING', 'DONE'].map(s => `<button class="seg-btn ${x.status === s ? 'on' : ''}" data-oid="${x.id}" data-ost="${s}">${s}</button>`).join('')}</div></div>`)).join('') : '<p class="empty">No orders yet. They appear here as soon as a customer buys.</p>';
}
function renderAdminMenu() {
  $('#flList').innerHTML = state.flavours.map(f => `<span class="chip c${f.id % 4}">${esc(f.name)} <button class="x" data-delfl="${f.id}" data-name="${esc(f.name)}" aria-label="Delete flavour ${esc(f.name)}">×</button></span>`).join('') || '<p class="empty">No flavours.</p>';
  $('#pick').innerHTML = state.flavours.map(f => `<label class="chip c${f.id % 4}"><input type="checkbox" value="${f.id}"> ${esc(f.name)}</label>`).join('');
  const cats = new Map([[1, 'Cone'], [2, 'Cup']]); state.menu.forEach(i => { if (i.category?.name) cats.set(i.category.id, i.category.name); });
  $('#icCat').innerHTML = [...cats].map(([id, n]) => `<option value="${id}">${esc(n)}</option>`).join('');
  $('#icList').innerHTML = state.menu.map(i => card(i, true)).join('');
}
async function adminDo(fn, ok) { try { await fn(); if (ok) toast(ok); await loadMenu(); } catch (e) { toast(e.message, true); } }
$('#flForm').addEventListener('submit', e => { e.preventDefault(); const name = $('#fn').value.trim(); adminDo(() => api('POST', '/flavours', { name }), 'Flavour added'); e.target.reset(); });
$('#icForm').addEventListener('submit', e => {
  e.preventDefault();
  const body = { name: $('#icName').value.trim(), price: Number($('#icPrice').value), category: { id: Number($('#icCat').value) }, flavours: $$('#pick input:checked').map(c => ({ id: Number(c.value) })) };
  adminDo(() => api('POST', '/icecreams', body), 'Ice-cream added'); e.target.reset();
});

/* ---------- clicks ---------- */
document.addEventListener('click', async e => {
  const b = e.target instanceof Element ? e.target.closest('button') : null; if (!b) return; const d = b.dataset;
  if (d.mode) return setMode(d.mode);
  if ('logout' in d) return logout();
  if (d.tab) return setTab(d.tab);
  if (d.flt) { state.filter = d.flt; return renderMenu(); }
  if ('fltclear' in d) { state.filter = null; return renderMenu(); }
  if (d.add) { const i = state.menu.find(x => x.id === Number(d.add)); if (i) { const c = state.cart.get(i.id) || { id: i.id, name: i.name, price: Number(i.price), qty: 0 }; c.qty = Math.min(c.qty + 1, 50); state.cart.set(i.id, c); renderCart(); toast(`${i.name} added`); } return; }
  if (d.qty) { const c = state.cart.get(Number(d.qty)); if (c) { c.qty += Number(d.dir); if (c.qty < 1) state.cart.delete(c.id); else c.qty = Math.min(c.qty, 50); renderCart(); } return; }
  if (d.cancel) { if (!confirm(`Cancel order #${d.cancel}?`)) return; try { await api('POST', `/orders/${d.cancel}/cancel`); toast('Order cancelled'); } catch (ex) { toast(ex.message, true); } return loadMine(); }
  if (b.id === 'buy') return buy();
  if (d.ost) { try { await api('PATCH', `/orders/${d.oid}/status`, { status: d.ost }); await loadOrders(false); } catch (ex) { toast(ex.message, true); } return; }
  if (d.delic && confirm(`Delete “${d.name}” from the menu?`)) adminDo(() => api('DELETE', '/icecreams/' + d.delic), 'Ice-cream deleted');
  if (d.delfl && confirm(`Delete the flavour “${d.name}”?`)) adminDo(() => api('DELETE', '/flavours/' + d.delfl), 'Flavour deleted');
});

/* ---------- start ---------- */
setInterval(() => {
  if (document.hidden || !state.me) return;
  if (state.me.role === 'ADMIN') loadOrders(true).catch(() => {}); else loadMine().catch(() => {});
}, 8000);
(async () => { try { await enter(); } catch (e) { show('auth'); } })();
