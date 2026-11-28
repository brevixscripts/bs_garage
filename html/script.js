const RES = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'bs_garage';
const $ = (s) => document.querySelector(s);

const post = (name, data = {}) =>
    fetch(`https://${RES}/${name}`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify(data)
    }).then((r) => r.json()).catch(() => ({}));

const state = {
    open: false,
    mode: 'garage',
    location: null,
    vehicles: [],
    filter: 'all',
    search: '',
    sort: 'name',
    selected: null,
    detailTab: 'overview',
    invTab: 'trunk',
    money: 0,
    transferPrice: 0,
    impoundPrice: 0,
    shared: false,
    imagePath: '',
    busy: false
};

const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const money = (n) => `$${Math.floor(Number(n) || 0).toLocaleString('en-US')}`;
const pct = (v, max) => Math.max(0, Math.min(100, Math.round(((Number(v) || 0) / max) * 100)));

function vehImgSources(name) {
    const n = encodeURIComponent(String(name || '').toLowerCase());
    return [
        `images/${n}.png`,
        `images/${n}.webp`,
        `images/${n}.jpg`,
        `https://docs.fivem.net/vehicles/${n}.webp`
    ];
}

window.vehImgError = function (img) {
    const step = (Number(img.dataset.step) || 0) + 1;
    const sources = vehImgSources(img.dataset.name);
    if (step < sources.length) {
        img.dataset.step = String(step);
        img.src = sources[step];
    } else {
        img.parentElement?.classList.add('noimg');
        img.remove();
    }
};

function vehImgTag(name, lazy = false) {
    const safe = esc(String(name || '').toLowerCase());
    const first = vehImgSources(name)[0];
    return `<img src="${first}" data-name="${safe}" data-step="0"${lazy ? ' loading="lazy"' : ''} onerror="vehImgError(this)">`;
}

const GTA_COLORS = ('0d1116,1c1d21,32383d,454b4f,999da0,c2c4c6,979a97,637380,63625c,3c3f47,444e54,1d2129,13181f,26282a,515554,151921,1e2429,333a3c,8c9095,39434d,506272,1e232f,363a3f,a0a199,d3d3d3,b7bfca,778794,c00e1a,da1918,b6111b,a51e23,7b1a22,8e1b1f,6f1818,49111d,b60f25,d44a17,c2944f,f78616,cf1f21,732021,f27d20,ffc91f,9c1016,de0f18,8f1e17,a94744,b16c51,371c25,132428,122e2b,12383c,31423f,155c2d,1b6770,66b81f,22383e,1d5a3f,2d423f,45594b,65867f,222e46,233155,304c7e,47578f,637ba7,394762,d6e7f1,76afbe,345e72,0b9cf1,2f2d52,282c4d,2354a1,6ea3c6,112552,1b203e,275190,608592,2446a8,4271e1,3b39e0,1f2852,253aa7,1c3551,4c5f81,58688e,74b5d8,ffcf20,fbe212,916532,e0e13d,98d223,9b8c78,503218,473f2b,221b19,653f23,775c3e,ac9975,6c6b4b,402e2b,a4965f,46231a,752b19,bfae7b,dfd5b2,f7edd5,3a2a1b,785f33,b5a079,fffff6,eaeaea,b0ab94,453831,2a282b,726c57,6a747c,354158,9ba0a8,5870a1,eae6de,dfddd0,f2ad2e,f9a458,83c566,f1cc40,4cc3da,4e6443,bcac8f,f8b658,fcf9f1,fffffb,81844c,ffffff,f21f99,fdd6cd,df5891,f6ae20,b0ee6e,08e9fa,0a0c17,0c0d18,0e0d14,9f9e8a,621276,0b1421,11141a,6b1f7b,1e1d22,bc1917,2d362a,696748,7a6c55,c3b492,5a6352,81827f,afd6e4,7a6440,7f6a48').split(',');

function colorHex(c) {
    if (Array.isArray(c)) return `rgb(${c[0] | 0},${c[1] | 0},${c[2] | 0})`;
    if (c && typeof c === 'object' && 'r' in c) return `rgb(${c.r | 0},${c.g | 0},${c.b | 0})`;
    const i = Number(c);
    if (Number.isInteger(i) && GTA_COLORS[i]) return `#${GTA_COLORS[i]}`;
    return '#555';
}
function colorLabel(c) {
    if (Array.isArray(c) || (c && typeof c === 'object')) return 'Custom';
    return Number.isInteger(Number(c)) ? `#${c}` : '-';
}

function statusOf(v) {
    const loc = state.location?.id;
    const st = v.state === true ? 1 : (v.state === false ? 0 : Number(v.state));
    if (state.mode === 'impound') {
        if (st === 0 && v.inWorld) return { key: 'out', label: 'In City', cls: 'out' };
        return { key: 'impound', label: 'Impounded', cls: 'bad' };
    }
    if (st === 1 && v.garage === loc) return { key: 'here', label: 'In Garage', cls: 'ok' };
    if (st === 1) return { key: 'elsewhere', label: 'Other Garage', cls: 'warn' };
    if (st === 0 && v.inWorld) return { key: 'out', label: 'In City', cls: 'out' };
    return { key: 'impound', label: 'Impounded', cls: 'bad' };
}

const FILTERS = {
    garage: [
        { key: 'all', label: 'All', icon: 'fa-layer-group' },
        { key: 'here', label: 'In This Garage', icon: 'fa-warehouse' },
        { key: 'elsewhere', label: 'Other Garage', icon: 'fa-route' },
        { key: 'out', label: 'In City', icon: 'fa-location-dot' },
        { key: 'impound', label: 'Impounded', icon: 'fa-lock' }
    ],
    impound: [
        { key: 'all', label: 'All', icon: 'fa-layer-group' },
        { key: 'impound', label: 'Impounded', icon: 'fa-lock' },
        { key: 'out', label: 'In City', icon: 'fa-location-dot' }
    ]
};

const TYPE_ICON = { car: 'fa-car-side', boat: 'fa-ship', air: 'fa-helicopter' };

const PERF = [
    { key: 'modEngine', label: 'Engine', icon: 'fa-gears', max: 4 },
    { key: 'modBrakes', label: 'Brakes', icon: 'fa-circle-stop', max: 3 },
    { key: 'modTransmission', label: 'Transmission', icon: 'fa-gear', max: 3 },
    { key: 'modSuspension', label: 'Suspension', icon: 'fa-arrows-up-down', max: 4 },
    { key: 'modArmor', label: 'Armor', icon: 'fa-shield-halved', max: 5 }
];
const VISUAL_KEYS = ['modSpoilers', 'modFrontBumper', 'modRearBumper', 'modSideSkirt', 'modExhaust', 'modFrame', 'modGrille', 'modHood', 'modFender', 'modRightFender', 'modRoof', 'modFrontWheels', 'modBackWheels', 'modPlateHolder', 'modVanityPlate', 'modTrimA', 'modOrnaments', 'modDashboard', 'modDial', 'modDoorSpeaker', 'modSeats', 'modSteeringWheel', 'modShifterLeavers', 'modAPlate', 'modSpeakers', 'modTrunk', 'modHydrolic', 'modEngineBlock', 'modAirFilter', 'modStruts', 'modArchCover', 'modAerials', 'modTrimB', 'modTank', 'modWindows', 'modLivery', 'modHorns'];

function tuningOf(p = {}) {
    const neon = Array.isArray(p.neonEnabled) ? p.neonEnabled.some(Boolean) : !!p.neonEnabled;
    const visual = VISUAL_KEYS.filter((k) => typeof p[k] === 'number' && p[k] >= 0).length;
    return {
        perf: PERF.map((m) => ({ ...m, level: Math.max(0, Math.min(m.max, (typeof p[m.key] === 'number' ? p[m.key] : -1) + 1)) })),
        features: [
            { label: 'Turbo', icon: 'fa-wind', on: !!p.modTurbo },
            { label: 'Xenon', icon: 'fa-lightbulb', on: !!p.modXenon },
            { label: 'Neon', icon: 'fa-wand-magic-sparkles', on: neon },
            { label: 'Window Tint', icon: 'fa-square', on: Number(p.windowTint) > 0 },
            { label: 'Livery', icon: 'fa-palette', on: (Number(p.modLivery) >= 0) || (Number(p.livery) > 0) },
            { label: 'Tire Smoke', icon: 'fa-smog', on: !!p.modSmokeEnabled }
        ],
        visual,
        color1: p.color1,
        color2: p.color2
    };
}

function setDropdownOpen(open) {
    const dd = $('#sortDropdown');
    dd.classList.toggle('open', open);
    $('#sortTrigger').setAttribute('aria-expanded', String(open));
}

function setSort(value) {
    state.sort = value;
    document.querySelectorAll('#sortMenu .dd-item').forEach((btn) => {
        const active = btn.dataset.value === value;
        btn.classList.toggle('active', active);
        if (active) $('#sortLabel').textContent = btn.querySelector('span').textContent;
    });
    setDropdownOpen(false);
    renderGrid();
}

function counts() {
    const c = { all: state.vehicles.length, here: 0, elsewhere: 0, out: 0, impound: 0 };
    state.vehicles.forEach((v) => c[statusOf(v).key]++);
    return c;
}

function renderHeader() {
    const c = counts();
    $('#filterNav').innerHTML = FILTERS[state.mode].map((f) => `
        <button class="filter-pill ${state.filter === f.key ? 'active' : ''}" data-filter="${f.key}">
            <i class="fa-solid ${f.icon}"></i><span>${f.label}</span><span class="count">${c[f.key] ?? 0}</span>
        </button>`).join('');

    $('#statTotal').textContent = c.all;
    $('#statHere').textContent = state.mode === 'impound' ? c.impound : c.here;
    $('#statHereLabel').textContent = state.mode === 'impound' ? 'Impounded' : 'Here';
    $('#statOut').textContent = c.out;
    $('#money').textContent = money(state.money);
}

function visibleVehicles() {
    const q = state.search.trim().toLowerCase();
    let list = state.vehicles.filter((v) => {
        if (state.filter !== 'all' && statusOf(v).key !== state.filter) return false;
        if (!q) return true;
        return [v.label, v.nickname, v.plate, v.brand, v.model].some((s) => String(s || '').toLowerCase().includes(q));
    });
    const by = {
        name: (a, b) => (a.nickname || a.label).localeCompare(b.nickname || b.label, 'en'),
        plate: (a, b) => a.plate.localeCompare(b.plate),
        engine: (a, b) => (b.engine + b.body) - (a.engine + a.body),
        fuel: (a, b) => b.fuel - a.fuel
    };
    return list.sort(by[state.sort] || by.name);
}

function bar(type, value, max) {
    const p = pct(value, max);
    return `<div class="track"><div class="fill ${type} ${p < 25 ? 'low' : ''}" style="width:${p}%"></div></div>`;
}

function renderGrid() {
    const list = visibleVehicles();
    const icon = TYPE_ICON[state.location?.type] || 'fa-car-side';
    $('#empty').classList.toggle('hidden', list.length > 0);

    $('#grid').innerHTML = list.map((v, i) => {
        const st = statusOf(v);
        return `
        <div class="card ${state.selected === v.plate ? 'selected' : ''} ${v.valid ? '' : 'disabled'}" data-plate="${esc(v.plate)}" style="animation-delay:${Math.min(i, 12) * 20}ms">
            <div class="card-media">
                ${vehImgTag(v.image, true)}
                <i class="fa-solid ${icon} fallback"></i>
                <span class="badge ${st.cls}">${st.label}</span>
                <span class="card-class">${esc(v.className)}</span>
            </div>
            <div class="card-body">
                <div class="card-title">
                    <div>
                        <h4>${esc(v.nickname || v.label)}</h4>
                        <small>${esc(v.nickname ? v.label : (v.brand || (st.key === 'elsewhere' && v.garageLabel) || '—'))}</small>
                    </div>
                    <span class="plate-mini">${esc(v.plate)}</span>
                </div>
                <div class="mini-bars">
                    <div class="mini-bar"><small><i class="fa-solid fa-gas-pump"></i>${pct(v.fuel, 100)}%</small>${bar('fuel', v.fuel, 100)}</div>
                    <div class="mini-bar"><small><i class="fa-solid fa-oil-can"></i>${pct(v.engine, 1000)}%</small>${bar('engine', v.engine, 1000)}</div>
                    <div class="mini-bar"><small><i class="fa-solid fa-car-burst"></i>${pct(v.body, 1000)}%</small>${bar('body', v.body, 1000)}</div>
                </div>
            </div>
        </div>`;
    }).join('');
}

function itemsHTML(items) {
    if (!items || !items.length) {
        return `<div class="items-empty"><i class="fa-solid fa-box-open"></i>Empty storage</div>`;
    }
    return items.map((it) => `
        <div class="item" title="${esc(it.label)} x${it.count}">
            ${state.imagePath ? `<img src="${state.imagePath}${encodeURIComponent(it.name)}.png" onerror="this.outerHTML='<i class=\\'fa-solid fa-cube ico\\'></i>'">` : `<i class="fa-solid fa-cube ico"></i>`}
            <span class="cnt">x${it.count}</span>
            <span class="lbl">${esc(it.label)}</span>
        </div>`).join('');
}

function actionsHTML(v, st) {
    const rename = `<button class="btn btn-ghost" data-action="rename"><i class="fa-solid fa-pen"></i><span>Rename</span></button>`;
    let main = '', notice = '';

    if (!v.valid) {
        notice = `<div class="notice bad"><i class="fa-solid fa-triangle-exclamation"></i><span>This vehicle model is missing from the server and cannot be spawned.</span></div>`;
    }

    if (state.mode === 'impound') {
        if (st.key === 'impound') {
            main = `<button class="btn btn-primary" data-action="takeOut" ${v.valid ? '' : 'disabled'}><i class="fa-solid fa-unlock"></i><span>Release</span><span class="price">${money(state.impoundPrice)}</span></button>`;
        } else {
            notice ||= `<div class="notice info"><i class="fa-solid fa-circle-info"></i><span>This vehicle is currently out in the city and cannot be released.</span></div>`;
            main = `<button class="btn btn-primary" data-action="locate"><i class="fa-solid fa-location-crosshairs"></i><span>Locate</span></button>`;
        }
    } else {
        switch (st.key) {
            case 'here':
                main = `<button class="btn btn-primary" data-action="takeOut" ${v.valid ? '' : 'disabled'}><i class="fa-solid fa-key"></i><span>Take Out</span></button>`;
                break;
            case 'elsewhere':
                if (state.shared) {
                    main = `<button class="btn btn-primary" data-action="takeOut" ${v.valid ? '' : 'disabled'}><i class="fa-solid fa-key"></i><span>Take Out</span></button>`;
                } else {
                    notice ||= `<div class="notice"><i class="fa-solid fa-route"></i><span>Parked at <b>${esc(v.garageLabel)}</b>. You can transfer it here.</span></div>`;
                    main = `<button class="btn btn-primary" data-action="transfer"><i class="fa-solid fa-truck-arrow-right"></i><span>Transfer</span><span class="price">${money(state.transferPrice)}</span></button>`;
                }
                break;
            case 'out':
                notice ||= `<div class="notice info"><i class="fa-solid fa-circle-info"></i><span>This vehicle is currently out in the city.</span></div>`;
                main = `<button class="btn btn-primary" data-action="locate"><i class="fa-solid fa-location-crosshairs"></i><span>Locate</span></button>`;
                break;
            case 'impound':
                notice ||= `<div class="notice bad"><i class="fa-solid fa-lock"></i><span>This vehicle is impounded. Visit the impound lot to retrieve it.</span></div>`;
                main = `<button class="btn btn-primary" data-action="markImpound"><i class="fa-solid fa-map-location-dot"></i><span>Mark Impound</span></button>`;
                break;
        }
    }
    return { notice, html: `${main}${rename}` };
}

function tabContentHTML(v, t, trunk, glove, act) {
    const sumCount = (arr) => arr.reduce((s, i) => s + (Number(i.count) || 0), 0);

    if (state.detailTab === 'tuning') {
        return `
            <div class="section">
                <div class="tune-list">
                    ${t.perf.map((m) => `
                        <div class="tune">
                            <span class="name"><i class="fa-solid ${m.icon}"></i>${m.label}</span>
                            <div class="segs">${Array.from({ length: m.max }, (_, i) => `<span class="seg ${i < m.level ? 'on' : ''}"></span>`).join('')}</div>
                            <span class="lvl">${m.level}/${m.max}</span>
                        </div>`).join('')}
                </div>
                <div class="chips">
                    ${t.features.map((f) => `<span class="chip ${f.on ? 'on' : ''}"><i class="fa-solid ${f.icon}"></i>${f.label}</span>`).join('')}
                    <span class="chip ${t.visual ? 'on' : ''}"><i class="fa-solid fa-spray-can-sparkles"></i>${t.visual} visual mods</span>
                </div>
                <div class="colors">
                    <div class="color"><span class="swatch" style="background:${colorHex(t.color1)}"></span><div><small>Primary</small><span>${colorLabel(t.color1)}</span></div></div>
                    <div class="color"><span class="swatch" style="background:${colorHex(t.color2)}"></span><div><small>Secondary</small><span>${colorLabel(t.color2)}</span></div></div>
                </div>
            </div>`;
    }

    if (state.detailTab === 'storage') {
        const items = state.invTab === 'trunk' ? trunk : glove;
        return `
            <div class="section">
                <div class="inv-tabs">
                    <button class="inv-tab ${state.invTab === 'trunk' ? 'active' : ''}" data-inv-tab="trunk"><i class="fa-solid fa-car-rear"></i> Trunk<span class="n">${sumCount(trunk)}</span></button>
                    <button class="inv-tab ${state.invTab === 'glovebox' ? 'active' : ''}" data-inv-tab="glovebox"><i class="fa-solid fa-toolbox"></i> Glovebox<span class="n">${sumCount(glove)}</span></button>
                </div>
                <div class="items">${itemsHTML(items)}</div>
            </div>`;
    }

    return `
        ${act.notice ? `<div class="section">${act.notice}</div>` : ''}
        <div class="section">
            <div class="cond">
                <div class="cond-row"><div class="label"><span><i class="fa-solid fa-gas-pump"></i>Fuel</span><b>${pct(v.fuel, 100)}%</b></div>${bar('fuel', v.fuel, 100)}</div>
                <div class="cond-row"><div class="label"><span><i class="fa-solid fa-oil-can"></i>Engine</span><b>${pct(v.engine, 1000)}%</b></div>${bar('engine', v.engine, 1000)}</div>
                <div class="cond-row"><div class="label"><span><i class="fa-solid fa-car-burst"></i>Body</span><b>${pct(v.body, 1000)}%</b></div>${bar('body', v.body, 1000)}</div>
            </div>
        </div>
        <div class="section">
            <div class="info-grid">
                <div class="info"><small>Garage</small><strong>${esc(v.garageLabel)}</strong></div>
                <div class="info"><small>Class</small><strong>${esc(v.className)}</strong></div>
                <div class="info"><small>Model</small><strong>${esc(String(v.image).toUpperCase())}</strong></div>
                <div class="info"><small>Impounds</small><strong>${v.impounds || 0} time(s)</strong></div>
            </div>
        </div>`;
}

function renderDetails() {
    const v = state.vehicles.find((x) => x.plate === state.selected);
    $('#detailsEmpty').classList.toggle('hidden', !!v);
    $('#detailsBody').classList.toggle('hidden', !v);
    if (!v) return;

    const st = statusOf(v);
    const t = tuningOf(v.props);
    const icon = TYPE_ICON[state.location?.type] || 'fa-car-side';
    const trunk = v.trunk || [], glove = v.glovebox || [];
    const totalItems = trunk.reduce((s, i) => s + (Number(i.count) || 0), 0) + glove.reduce((s, i) => s + (Number(i.count) || 0), 0);
    const act = actionsHTML(v, st);

    $('#detailsBody').innerHTML = `
        <div class="detail-media">
            ${vehImgTag(v.image, false)}
            <i class="fa-solid ${icon} fallback"></i>
            <span class="badge ${st.cls}">${st.label}</span>
            <span class="detail-class">${esc(v.className)}</span>
        </div>

        <div class="detail-header">
            <div class="names">
                <div class="brand-name">${esc(v.brand || v.className)}</div>
                <h3>${esc(v.label)}</h3>
                <div class="nick">
                    <i class="fa-solid fa-tag"></i>
                    <span>${esc(v.nickname || 'No nickname')}</span>
                    <button data-action="rename" title="Rename"><i class="fa-solid fa-pen"></i></button>
                </div>
            </div>
            <div class="plate"><div class="eu"><span>B</span><span>S</span></div><div class="num">${esc(v.plate)}</div></div>
        </div>

        <div class="detail-tabs">
            <button class="dtab ${state.detailTab === 'overview' ? 'active' : ''}" data-dtab="overview">
                <i class="fa-solid fa-gauge-high"></i><span>Condition</span>
            </button>
            <button class="dtab ${state.detailTab === 'tuning' ? 'active' : ''}" data-dtab="tuning">
                <i class="fa-solid fa-screwdriver-wrench"></i><span>Tuning</span>
            </button>
            <button class="dtab ${state.detailTab === 'storage' ? 'active' : ''}" data-dtab="storage">
                <i class="fa-solid fa-box"></i><span>Storage</span><span class="n">${totalItems}</span>
            </button>
        </div>

        <div class="details-scroll">${tabContentHTML(v, t, trunk, glove, act)}</div>
        <div class="actions">${act.html}</div>`;
}

function render() {
    renderHeader();
    renderGrid();
    renderDetails();
}

const NOTIFY_ICON = { success: 'fa-circle-check', error: 'fa-circle-xmark', warning: 'fa-triangle-exclamation', info: 'fa-circle-info' };
const NOTIFY_TITLE = { success: 'Success', error: 'Error', warning: 'Warning', info: 'Garage' };

function notify(text, type = 'info', title, duration = 4500) {
    const el = document.createElement('div');
    el.className = `toast ${type}`;
    el.innerHTML = `
        <div class="toast-icon"><i class="fa-solid ${NOTIFY_ICON[type] || NOTIFY_ICON.info}"></i></div>
        <div class="toast-body"><small>${esc(title || NOTIFY_TITLE[type] || 'BS Garage')}</small><p>${esc(text)}</p></div>
        <div class="toast-progress" style="animation-duration:${duration}ms"></div>`;
    const stack = $('#notify');
    stack.appendChild(el);
    while (stack.children.length > 5) stack.firstChild.remove();
    setTimeout(() => { el.classList.add('out'); setTimeout(() => el.remove(), 280); }, duration);
}

let modalResolve = null;
function modal({ title, text, icon = 'fa-circle-question', confirm = 'Confirm', input = null }) {
    $('#modalTitle').textContent = title;
    $('#modalText').innerHTML = text;
    $('#modalIcon').innerHTML = `<i class="fa-solid ${icon}"></i>`;
    $('#modalConfirm').textContent = confirm;
    const inp = $('#modalInput');
    inp.classList.toggle('hidden', input === null);
    if (input !== null) { inp.value = input; setTimeout(() => { inp.focus(); inp.select(); }, 50); }
    $('#modalLayer').classList.remove('hidden');
    return new Promise((resolve) => { modalResolve = resolve; });
}
function closeModal(result) {
    $('#modalLayer').classList.add('hidden');
    if (modalResolve) { modalResolve(result); modalResolve = null; }
}
$('#modalCancel').addEventListener('click', () => closeModal(null));
$('#modalConfirm').addEventListener('click', () => closeModal($('#modalInput').classList.contains('hidden') ? true : $('#modalInput').value));
$('#modalInput').addEventListener('keydown', (e) => { if (e.key === 'Enter') $('#modalConfirm').click(); });

async function withLoading(btn, fn) {
    if (state.busy) return;
    state.busy = true;
    btn?.classList.add('loading');
    try { await fn(); } finally { state.busy = false; btn?.classList.remove('loading'); }
}

async function doAction(action, btn) {
    const v = state.vehicles.find((x) => x.plate === state.selected);
    if (!v) return;

    if (action === 'takeOut') {
        if (state.mode === 'impound') {
            const ok = await modal({ title: 'Release Vehicle', icon: 'fa-unlock', confirm: 'Release',
                text: `Are you sure you want to release <b>${esc(v.nickname || v.label)}</b>?<br>Fee: <b>${money(state.impoundPrice)}</b>` });
            if (!ok) return;
        }
        return withLoading(btn, async () => {
            const res = await post('takeOut', { plate: v.plate, model: v.model, label: v.nickname || v.label });
            if (res.error) notify(res.error, 'error');
        });
    }

    if (action === 'transfer') {
        const ok = await modal({ title: 'Transfer Vehicle', icon: 'fa-truck-arrow-right', confirm: 'Transfer',
            text: `Transfer <b>${esc(v.nickname || v.label)}</b> to:<br><b>${esc(state.location.label)}</b><br><br>Fee: <b>${money(state.transferPrice)}</b>` });
        if (!ok) return;
        return withLoading(btn, async () => {
            const res = await post('transfer', { plate: v.plate });
            if (res.error) return notify(res.error, 'error');
            v.garage = res.garage; v.garageLabel = res.garageLabel;
            state.money = res.money ?? state.money;
            notify(res.message, 'success');
            render();
        });
    }

    if (action === 'rename') {
        const name = await modal({ title: 'Rename Vehicle', icon: 'fa-pen', confirm: 'Save',
            text: 'Enter a custom nickname for your vehicle. (Max 32 characters, leave empty to clear)', input: v.nickname || '' });
        if (name === null || name === undefined) return;
        const res = await post('rename', { plate: v.plate, name });
        if (res.error) return notify(res.error, 'error');
        v.nickname = res.nickname || null;
        notify(res.message, 'success');
        return render();
    }

    if (action === 'locate') {
        return withLoading(btn, async () => {
            const res = await post('locate', { plate: v.plate });
            notify(res.error || res.message, res.error ? 'error' : 'success');
        });
    }

    if (action === 'markImpound') {
        const res = await post('markImpound', { category: v.category });
        notify(res.error || res.message, res.error ? 'error' : 'success');
    }
}

document.addEventListener('click', (e) => {
    if (e.target.closest('#sortTrigger')) {
        return setDropdownOpen(!$('#sortDropdown').classList.contains('open'));
    }
    const ddItem = e.target.closest('#sortMenu .dd-item');
    if (ddItem) return setSort(ddItem.dataset.value);
    if (!e.target.closest('#sortDropdown')) setDropdownOpen(false);

    const nav = e.target.closest('[data-filter]');
    if (nav) { state.filter = nav.dataset.filter; return render(); }

    const card = e.target.closest('.card');
    if (card) {
        state.selected = card.dataset.plate;
        document.querySelectorAll('.card').forEach((c) => c.classList.toggle('selected', c === card));
        return renderDetails();
    }

    const dtab = e.target.closest('[data-dtab]');
    if (dtab) { state.detailTab = dtab.dataset.dtab; return renderDetails(); }

    const invTab = e.target.closest('[data-inv-tab]');
    if (invTab) { state.invTab = invTab.dataset.invTab; return renderDetails(); }

    const act = e.target.closest('[data-action]');
    if (act) return doAction(act.dataset.action, act.classList.contains('btn') ? act : null);
});

$('#search').addEventListener('input', (e) => {
    state.search = e.target.value;
    $('#searchClear').classList.toggle('hidden', !state.search);
    renderGrid();
});
$('#searchClear').addEventListener('click', () => {
    state.search = '';
    $('#search').value = '';
    $('#searchClear').classList.add('hidden');
    $('#search').focus();
    renderGrid();
});
$('#closeBtn').addEventListener('click', () => close());

document.addEventListener('keydown', (e) => {
    if (e.key !== 'Escape' || !state.open) return;
    if ($('#sortDropdown').classList.contains('open')) return setDropdownOpen(false);
    if (!$('#modalLayer').classList.contains('hidden')) return closeModal(null);
    close();
});

function open(data) {
    state.open = true;
    $('#prompt').classList.add('hidden');

    state.mode = data.mode || 'garage';
    state.location = data.location;
    state.vehicles = data.vehicles || [];
    state.money = data.money || 0;
    state.transferPrice = data.transferPrice || 0;
    state.impoundPrice = data.impoundPrice || 0;
    state.shared = !!data.shared;
    state.imagePath = data.imagePath || '';
    state.filter = state.mode === 'impound' ? 'impound' : 'all';
    state.search = '';
    state.detailTab = 'overview';
    state.invTab = 'trunk';
    state.selected = null;
    $('#search').value = '';
    $('#searchClear').classList.add('hidden');
    setDropdownOpen(false);

    const isImp = state.mode === 'impound';
    $('#locMode').textContent = isImp ? 'Impound' : ({ car: 'Garage', boat: 'Marina', air: 'Hangar' }[data.location.type] || 'Garage');
    $('#locName').textContent = data.location.label;
    $('#locIcon').innerHTML = `<i class="fa-solid ${isImp ? 'fa-truck-pickup' : ({ car: 'fa-warehouse', boat: 'fa-anchor', air: 'fa-plane-departure' }[data.location.type] || 'fa-warehouse')}"></i>`;
    $('#subtitle').textContent = isImp
        ? 'Retrieve your impounded vehicles'
        : `Welcome, ${data.playerName || 'driver'}! Select a vehicle to inspect.`;

    const first = visibleVehicles()[0];
    if (first) state.selected = first.plate;

    $('#app').classList.remove('hidden', 'closing');
    render();
}

function close(fromGame) {
    if (!state.open) return;
    state.open = false;
    setDropdownOpen(false);
    closeModal(null);
    $('#app').classList.add('closing');
    setTimeout(() => { if (!state.open) $('#app').classList.add('hidden'); }, 200);
    if (!fromGame) post('close');
}

window.addEventListener('message', (e) => {
    const d = e.data || {};
    switch (d.action) {
        case 'open': open(d.data); break;
        case 'close': close(true); break;
        case 'notify': notify(d.text, d.type, d.title); break;
        case 'prompt': {
            const p = $('#prompt');
            if (d.show && !state.open) {
                $('#promptKey').textContent = d.key || 'E';
                $('#promptText').textContent = d.text || '';
                p.classList.remove('hidden');
                p.style.animation = 'none'; void p.offsetWidth; p.style.animation = '';
            } else {
                p.classList.add('hidden');
            }
            break;
        }
    }
});
