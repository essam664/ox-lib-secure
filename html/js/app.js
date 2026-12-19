// ox_lib_secure v2 NUI — black/red glass.
// Security: user text is only ever assigned via textContent; icons come from
// a fixed whitelist below, never from payload markup.
(function () {
    'use strict';

    var RESOURCE = window.GetParentResourceName ? GetParentResourceName() : 'ox_lib_secure';

    function post(name, data) {
        return fetch('https://' + RESOURCE + '/' + name, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json; charset=UTF-8' },
            body: JSON.stringify(data || {})
        }).catch(function () { /* NUI callback unavailable in browser preview */ });
    }

    function el(tag, className, text) {
        var node = document.createElement(tag);
        if (className) node.className = className;
        if (text !== undefined && text !== null) node.textContent = String(text);
        return node;
    }

    // Fixed icon set (stroke SVG paths). Unknown names fall back to a dot.
    var ICONS = {
        info: '<circle cx="12" cy="12" r="9"/><line x1="12" y1="11" x2="12" y2="16"/><line x1="12" y1="8" x2="12.01" y2="8"/>',
        success: '<path d="M22 11.08V12a10 10 0 1 1-5.93-9.14"/><polyline points="22 4 12 14.01 9 11.01"/>',
        check: '<polyline points="20 6 9 17 4 12"/>',
        warning: '<path d="M10.29 3.86L1.82 18a2 2 0 0 0 1.71 3h16.94a2 2 0 0 0 1.71-3L13.71 3.86a2 2 0 0 0-3.42 0z"/><line x1="12" y1="9" x2="12" y2="13"/><line x1="12" y1="17" x2="12.01" y2="17"/>',
        error: '<circle cx="12" cy="12" r="9"/><line x1="15" y1="9" x2="9" y2="15"/><line x1="9" y1="9" x2="15" y2="15"/>',
        critical: '<polygon points="7.86 2 16.14 2 22 7.86 22 16.14 16.14 22 7.86 22 2 16.14 2 7.86 7.86 2"/><line x1="12" y1="8" x2="12" y2="12"/><line x1="12" y1="16" x2="12.01" y2="16"/>',
        system: '<circle cx="12" cy="12" r="3"/><path d="M19.4 15a1.65 1.65 0 0 0 .33 1.82l.06.06a2 2 0 1 1-2.83 2.83l-.06-.06a1.65 1.65 0 0 0-1.82-.33 1.65 1.65 0 0 0-1 1.51V21a2 2 0 1 1-4 0v-.09A1.65 1.65 0 0 0 9 19.4a1.65 1.65 0 0 0-1.82.33l-.06.06a2 2 0 1 1-2.83-2.83l.06-.06a1.65 1.65 0 0 0 .33-1.82 1.65 1.65 0 0 0-1.51-1H3a2 2 0 1 1 0-4h.09A1.65 1.65 0 0 0 4.6 9a1.65 1.65 0 0 0-.33-1.82l-.06-.06a2 2 0 1 1 2.83-2.83l.06.06a1.65 1.65 0 0 0 1.82.33H9a1.65 1.65 0 0 0 1-1.51V3a2 2 0 1 1 4 0v.09a1.65 1.65 0 0 0 1 1.51 1.65 1.65 0 0 0 1.82-.33l.06-.06a2 2 0 1 1 2.83 2.83l-.06.06a1.65 1.65 0 0 0-.33 1.82V9a1.65 1.65 0 0 0 1.51 1H21a2 2 0 1 1 0 4h-.09a1.65 1.65 0 0 0-1.51 1z"/>',
        user: '<path d="M20 21v-2a4 4 0 0 0-4-4H8a4 4 0 0 0-4 4v2"/><circle cx="12" cy="7" r="4"/>',
        car: '<path d="M5 17h-2v-6l2-5h9l4 5h3a2 2 0 0 1 2 2v4h-2"/><circle cx="7.5" cy="17.5" r="2.5"/><circle cx="16.5" cy="17.5" r="2.5"/>',
        money: '<line x1="12" y1="1" x2="12" y2="23"/><path d="M17 5H9.5a3.5 3.5 0 0 0 0 7h5a3.5 3.5 0 0 1 0 7H6"/>',
        shield: '<path d="M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10z"/>',
        box: '<path d="M21 8l-9-5-9 5v8l9 5 9-5z"/><path d="M3 8l9 5 9-5"/><line x1="12" y1="13" x2="12" y2="21"/>',
        dot: '<circle cx="12" cy="12" r="4"/>'
    };
    var ICON_ALIASES = {
        'circle-info': 'info', 'circle-check': 'success', 'triangle-exclamation': 'warning',
        'circle-xmark': 'error', 'xmark': 'error', 'gear': 'system', 'sack-dollar': 'money',
        'dollar-sign': 'money', 'shield-halved': 'shield', 'box-open': 'box', 'user-check': 'user'
    };

    function iconNode(name) {
        var key = String(name || '').toLowerCase().replace(/^fa[srlb]?-/, '');
        key = ICON_ALIASES[key] || key;
        var paths = ICONS[key] || ICONS.dot;
        var span = el('span');
        span.innerHTML = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">' + paths + '</svg>';
        return span;
    }

    // ---------------- notifications ----------------
    var notifWrap = document.getElementById('notifications');
    var activeNotifs = new Map();
    var POSITIONS = ['top-right', 'top-left', 'top', 'bottom-right', 'bottom-left',
        'bottom', 'center-left', 'center-right', 'center', 'left', 'right'];
    var TYPES = ['info', 'success', 'warning', 'error', 'critical', 'system'];

    function removeNotification(id) {
        var entry = activeNotifs.get(id);
        if (!entry) return;
        clearTimeout(entry.timeout);
        activeNotifs.delete(id);
        entry.node.classList.add('removing');
        setTimeout(function () { entry.node.remove(); }, 260);
    }

    function showNotification(n) {
        if (!n || typeof n !== 'object') return;
        var type = TYPES.indexOf(n.type) >= 0 ? n.type : 'info';
        var id = String(n.id || (Date.now() + Math.random()));
        if (activeNotifs.size >= 5) removeNotification(activeNotifs.keys().next().value);
        if (activeNotifs.has(id)) removeNotification(id);

        var node = el('div', 'notification glass type-' + type);
        var icon = iconNode(n.icon || type);
        icon.className = 'notification-icon';
        node.appendChild(icon);
        var content = el('div', 'notification-content');
        if (n.title) content.appendChild(el('div', 'notification-title', n.title));
        if (n.body || n.description) content.appendChild(el('div', 'notification-body', n.body || n.description));
        node.appendChild(content);
        var close = el('button', 'notification-close', '×');
        close.addEventListener('click', function () { removeNotification(id); });
        node.appendChild(close);
        var duration = Math.min(15000, Math.max(1000, Number(n.durationMs || n.duration) || 5000));
        var bar = el('div', 'notification-progress');
        bar.style.animationDuration = duration + 'ms';
        node.appendChild(bar);
        notifWrap.appendChild(node);
        activeNotifs.set(id, { node: node, timeout: setTimeout(function () { removeNotification(id); }, duration + 300) });
        if (n.sound !== false && window.OxSecureSounds) window.OxSecureSounds.play(n.soundName || type);
    }

    function setPosition(position) {
        if (POSITIONS.indexOf(position) < 0) position = 'top-right';
        notifWrap.className = 'notifications pos-' + position;
    }

    // ---------------- critical ----------------
    var critical = document.getElementById('critical');
    function showCritical(n) {
        document.getElementById('critical-title').textContent = (n && n.title) || 'تنبيه حرج';
        document.getElementById('critical-body').textContent = (n && (n.body || n.description)) || '';
        var icon = document.getElementById('critical-icon');
        icon.textContent = '';
        icon.appendChild(iconNode('critical'));
        critical.classList.remove('hidden');
        if (window.OxSecureSounds) window.OxSecureSounds.play('critical');
    }
    function hideCritical(notifyLua) {
        if (critical.classList.contains('hidden')) return;
        critical.classList.add('hidden');
        if (notifyLua) post('criticalClosed', {});
    }
    document.getElementById('critical-close').addEventListener('click', function () { hideCritical(true); });

    // ---------------- modal (input / alert / context) ----------------
    var modal = document.getElementById('modal');
    var modalBox = document.getElementById('modal-box');
    var modalState = null; // { id, kind, onKey }

    function closeModal() {
        modal.classList.add('hidden');
        modalBox.textContent = '';
        modalState = null;
    }

    function sendResult(id, value) {
        closeModal();
        post('libResult', { id: id, value: value });
    }

    function modalHead(title, onClose) {
        var head = el('div', 'modal-head');
        head.appendChild(el('h2', null, title || ''));
        if (onClose) {
            var btn = el('button', 'icon-btn', '×');
            btn.addEventListener('click', onClose);
            head.appendChild(btn);
        }
        return head;
    }

    function openInput(data) {
        modalBox.textContent = '';
        var allowCancel = !data.options || data.options.allowCancel !== false;
        var cancel = function () { if (allowCancel) sendResult(data.id, null); };
        modalBox.appendChild(modalHead(data.title, allowCancel ? cancel : null));
        var getters = [];

        (data.rows || []).forEach(function (row) {
            var field = el('div', 'field');
            var input;
            if (row.type === 'checkbox') {
                var rowEl = el('label', 'check-row');
                input = el('input'); input.type = 'checkbox';
                input.checked = row.default === true;
                input.disabled = !!row.disabled;
                rowEl.appendChild(input);
                rowEl.appendChild(el('span', null, row.label));
                field.appendChild(rowEl);
                getters.push(function () { return input.checked; });
            } else {
                var label = el('label', null, row.label);
                if (row.required) label.appendChild(el('span', 'req', ' *'));
                field.appendChild(label);
                if (row.description) field.appendChild(el('div', 'desc', row.description));

                if (row.type === 'select') {
                    input = el('select');
                    (row.options || []).forEach(function (opt) {
                        var o = el('option', null, opt.label);
                        o.value = opt.value;
                        input.appendChild(o);
                    });
                    if (row.default !== undefined && row.default !== null) input.value = String(row.default);
                    field.appendChild(input);
                    getters.push(function () { return input.value; });
                } else if (row.type === 'textarea') {
                    input = el('textarea');
                    input.placeholder = row.placeholder || '';
                    if (row.default) input.value = String(row.default);
                    field.appendChild(input);
                    getters.push(function () { return input.value; });
                } else if (row.type === 'slider') {
                    input = el('input'); input.type = 'range';
                    input.min = row.min !== null && row.min !== undefined ? row.min : 0;
                    input.max = row.max !== null && row.max !== undefined ? row.max : 100;
                    input.step = row.step || 1;
                    input.value = row.default !== undefined && row.default !== null ? row.default : input.min;
                    var val = el('div', 'slider-val', input.value);
                    input.addEventListener('input', function () { val.textContent = input.value; });
                    field.appendChild(input);
                    field.appendChild(val);
                    getters.push(function () { return Number(input.value); });
                } else if (row.type === 'color') {
                    input = el('input'); input.type = 'color';
                    input.value = /^#[0-9a-fA-F]{6}$/.test(String(row.default || '')) ? row.default : '#e11d2e';
                    field.appendChild(input);
                    getters.push(function () { return input.value; });
                } else {
                    input = el('input');
                    input.type = row.type === 'number' ? 'number'
                        : row.type === 'date' ? 'date'
                        : row.type === 'time' ? 'time' : 'text';
                    input.placeholder = row.placeholder || '';
                    if (row.min !== null && row.min !== undefined) input.min = row.min;
                    if (row.max !== null && row.max !== undefined) input.max = row.max;
                    if (row.default !== undefined && row.default !== null) input.value = String(row.default);
                    field.appendChild(input);
                    getters.push(row.type === 'number'
                        ? function () { return input.value === '' ? null : Number(input.value); }
                        : function () { return input.value; });
                }
                if (row.disabled) input.disabled = true;
            }
            field.dataset.required = row.required ? '1' : '';
            modalBox.appendChild(field);
        });

        var actions = el('div', 'modal-actions');
        if (allowCancel) {
            var cancelBtn = el('button', 'btn', 'إلغاء');
            cancelBtn.addEventListener('click', cancel);
            actions.appendChild(cancelBtn);
        }
        var confirmBtn = el('button', 'btn btn-primary', 'تأكيد');
        confirmBtn.addEventListener('click', function () {
            var values = getters.map(function (g) { return g(); });
            var fields = modalBox.querySelectorAll('.field');
            var valid = true;
            values.forEach(function (v, i) {
                var bad = fields[i] && fields[i].dataset.required === '1'
                    && (v === '' || v === null || v === undefined);
                if (fields[i]) fields[i].classList.toggle('invalid', !!bad);
                if (bad) valid = false;
            });
            if (valid) sendResult(data.id, values);
        });
        actions.appendChild(confirmBtn);
        modalBox.appendChild(actions);

        modalState = { id: data.id, kind: 'input', cancel: allowCancel ? cancel : null };
        modal.classList.remove('hidden');
        var first = modalBox.querySelector('input, textarea, select');
        if (first) setTimeout(function () { first.focus(); }, 30);
    }

    function openAlert(data) {
        modalBox.textContent = '';
        var cancel = function () { sendResult(data.id, data.cancel ? 'cancel' : null); };
        modalBox.appendChild(modalHead(data.header, data.cancel ? cancel : null));
        var content = el('div', 'alert-content' + (data.centered ? ' centered' : ''), data.content || '');
        modalBox.appendChild(content);
        var actions = el('div', 'modal-actions');
        if (data.cancel) {
            var cancelBtn = el('button', 'btn', (data.labels && data.labels.cancel) || 'إلغاء');
            cancelBtn.addEventListener('click', cancel);
            actions.appendChild(cancelBtn);
        }
        var confirmBtn = el('button', 'btn btn-primary', (data.labels && data.labels.confirm) || 'تأكيد');
        confirmBtn.addEventListener('click', function () { sendResult(data.id, 'confirm'); });
        actions.appendChild(confirmBtn);
        modalBox.appendChild(actions);
        modalState = { id: data.id, kind: 'alert', cancel: data.cancel ? cancel : null };
        modal.classList.remove('hidden');
        setTimeout(function () { confirmBtn.focus(); }, 30);
    }

    function openContext(data) {
        modalBox.textContent = '';
        var close = function () { sendResult(data.id, null); };
        modalBox.appendChild(modalHead(data.title, close));
        if (data.canBack) {
            var back = el('button', 'btn context-back', 'رجوع');
            back.addEventListener('click', function () { sendResult(data.id, { action: 'back' }); });
            modalBox.appendChild(back);
        }
        var list = el('div', 'context-list');
        var items = [];
        (data.options || []).forEach(function (opt) {
            var item = el('button', 'context-item'
                + (opt.disabled ? ' disabled' : '') + (opt.readOnly ? ' readonly' : ''));
            var icon = iconNode(opt.icon);
            icon.className = 'context-icon';
            item.appendChild(icon);
            var main = el('div', 'context-main');
            main.appendChild(el('div', 'context-title', opt.title || ''));
            if (opt.description) main.appendChild(el('div', 'context-desc', opt.description));
            (opt.metadata || []).forEach(function (m) {
                main.appendChild(el('div', 'context-meta',
                    m.value ? (m.label + ': ' + m.value) : m.label));
            });
            if (opt.progress !== null && opt.progress !== undefined) {
                var track = el('div', 'context-progress');
                var fill = el('div');
                fill.style.width = Math.min(100, Math.max(0, Number(opt.progress) || 0)) + '%';
                track.appendChild(fill);
                main.appendChild(track);
            }
            item.appendChild(main);
            if (opt.arrow || opt.menu) item.appendChild(el('span', 'context-arrow', '‹'));
            if (!opt.disabled && !opt.readOnly) {
                item.addEventListener('click', function () {
                    sendResult(data.id, { index: opt.index });
                });
            }
            list.appendChild(item);
            items.push({ node: item, opt: opt });
        });
        modalBox.appendChild(list);
        modalState = {
            id: data.id, kind: 'context', cancel: close,
            back: data.canBack ? function () { sendResult(data.id, { action: 'back' }); } : null,
            items: items, focused: -1
        };
        modal.classList.remove('hidden');
    }

    function contextKey(e) {
        var st = modalState;
        if (!st || st.kind !== 'context') return false;
        var enabled = st.items.filter(function (i) { return !i.opt.disabled && !i.opt.readOnly; });
        if (!enabled.length) return false;
        if (e.key === 'ArrowDown' || e.key === 'ArrowUp') {
            e.preventDefault();
            st.focused = e.key === 'ArrowDown'
                ? Math.min(enabled.length - 1, st.focused + 1)
                : Math.max(0, st.focused - 1);
            st.items.forEach(function (i) { i.node.classList.remove('focused'); });
            enabled[st.focused].node.classList.add('focused');
            enabled[st.focused].node.scrollIntoView({ block: 'nearest' });
            return true;
        }
        if (e.key === 'Enter' && st.focused >= 0) {
            sendResult(st.id, { index: enabled[st.focused].opt.index });
            return true;
        }
        return false;
    }

    document.addEventListener('keydown', function (e) {
        if (e.key === 'Escape') {
            if (!critical.classList.contains('hidden')) { hideCritical(true); return; }
            if (modalState && modalState.cancel) { modalState.cancel(); return; }
            return; // nothing open: never post closeUI blindly
        }
        if (e.key === 'Backspace' && modalState && modalState.back
            && !/INPUT|TEXTAREA|SELECT/.test(document.activeElement.tagName)) {
            modalState.back();
            return;
        }
        contextKey(e);
    });

    // ---------------- progress ----------------
    var progressWrap = document.getElementById('progress');
    var progressFill = document.getElementById('progress-fill');
    var circleWrap = document.getElementById('progress-circle');
    var circleFill = document.getElementById('circle-fill');
    var progressAnim = null;
    var CIRC = 263.9;

    function stopProgress() {
        if (progressAnim) cancelAnimationFrame(progressAnim);
        progressAnim = null;
        progressWrap.classList.add('hidden');
        circleWrap.classList.add('hidden');
    }

    function startProgress(data) {
        stopProgress();
        var duration = Math.min(60000, Math.max(100, Number(data.duration) || 3000));
        var wrap = data.circle ? circleWrap : progressWrap;
        document.getElementById(data.circle ? 'circle-label' : 'progress-label')
            .textContent = data.label || '';
        wrap.classList.remove('hidden');
        var started = performance.now();
        var tick = function (now) {
            var ratio = Math.min(1, (now - started) / duration);
            if (data.circle) circleFill.style.strokeDashoffset = String(CIRC * (1 - ratio));
            else progressFill.style.width = (ratio * 100) + '%';
            if (ratio < 1) progressAnim = requestAnimationFrame(tick);
        };
        progressAnim = requestAnimationFrame(tick);
    }

    // ---------------- skill check ----------------
    var skillWrap = document.getElementById('skill');
    var skillZone = document.getElementById('skill-zone');
    var skillMarker = document.getElementById('skill-marker');
    var skillKeyEl = document.getElementById('skill-key');
    var skillStageEl = document.getElementById('skill-stage');
    var skill = null;

    function skillStageStart() {
        var stage = skill.stages[skill.stage];
        var zoneWidth = Math.min(90, Math.max(5, Number(stage.areaSize) || 40));
        skill.zoneStart = 15 + Math.random() * (70 - zoneWidth * 0.7);
        skill.zoneWidth = zoneWidth;
        skillZone.style.left = skill.zoneStart + '%';
        skillZone.style.width = zoneWidth + '%';
        skill.key = skill.inputs[skill.stage % skill.inputs.length];
        skillKeyEl.textContent = skill.key.toUpperCase();
        skillStageEl.textContent = (skill.stage + 1) + ' / ' + skill.stages.length;
        skill.started = performance.now();
        skill.speed = 55 * (Number(stage.speedMultiplier) || 1); // %/s
        var tick = function (now) {
            if (!skill) return;
            var pos = ((now - skill.started) / 1000) * skill.speed;
            skill.pos = pos;
            skillMarker.style.left = Math.min(100, pos) + '%';
            if (pos >= 100) { finishSkill(false); return; }
            skill.raf = requestAnimationFrame(tick);
        };
        skill.raf = requestAnimationFrame(tick);
    }

    function finishSkill(ok) {
        if (!skill) return;
        var id = skill.id;
        cancelAnimationFrame(skill.raf);
        skill = null;
        skillWrap.classList.add('hidden');
        post('libResult', { id: id, value: ok === true });
    }

    function startSkill(data) {
        skill = {
            id: data.id,
            stages: (data.stages && data.stages.length) ? data.stages : [{ areaSize: 40, speedMultiplier: 1 }],
            inputs: (data.inputs && data.inputs.length) ? data.inputs : ['e'],
            stage: 0, pos: 0
        };
        skillWrap.classList.remove('hidden');
        skillStageStart();
    }

    function skillPress(key) {
        if (!skill || key !== skill.key) return;
        var inZone = skill.pos >= skill.zoneStart && skill.pos <= skill.zoneStart + skill.zoneWidth;
        cancelAnimationFrame(skill.raf);
        if (!inZone) { finishSkill(false); return; }
        skillKeyEl.classList.add('hit');
        setTimeout(function () { skillKeyEl.classList.remove('hit'); }, 150);
        skill.stage += 1;
        if (skill.stage >= skill.stages.length) finishSkill(true);
        else skillStageStart();
    }

    // ---------------- text UI / clipboard ----------------
    var textui = document.getElementById('textui');
    function showTextUI(data) {
        if (data.hide) { textui.classList.add('hidden'); return; }
        var positions = ['right-center', 'left-center', 'top-center', 'bottom-center'];
        var pos = positions.indexOf(data.position) >= 0 ? data.position : 'right-center';
        textui.className = 'textui pos-' + pos;
        textui.textContent = data.text || '';
    }

    function copyText(text) {
        var area = document.createElement('textarea');
        area.value = text || '';
        area.style.position = 'fixed';
        area.style.opacity = '0';
        document.body.appendChild(area);
        area.select();
        try { document.execCommand('copy'); } catch (e) { /* clipboard unavailable */ }
        area.remove();
    }

    // ---------------- legacy panel ----------------
    var mainUi = document.getElementById('main-ui');
    document.getElementById('ui-close').addEventListener('click', function () {
        mainUi.classList.add('hidden');
        post('closeUI', {});
    });

    // ---------------- message router ----------------
    window.addEventListener('message', function (event) {
        var data = event.data;
        if (!data || !data.action) return;
        switch (data.action) {
            case 'showNotification':
                showNotification(data.notification || data.data || data);
                break;
            case 'showCritical':
                showCritical(data.notification || data.data || data);
                break;
            case 'hideCritical': hideCritical(false); break;
            case 'removeNotification': removeNotification(String(data.id)); break;
            case 'clearAll':
                Array.from(activeNotifs.keys()).forEach(removeNotification);
                break;
            case 'setPosition': setPosition(data.position); break;
            case 'openUI': mainUi.classList.remove('hidden'); break;
            case 'closeUI': mainUi.classList.add('hidden'); break;
            case 'libInput': openInput(data); break;
            case 'libAlert': openAlert(data); break;
            case 'libContext': openContext(data); break;
            case 'libProgress': startProgress(data); break;
            case 'libSkillCheck': startSkill(data); break;
            case 'libSkillPress': skillPress(data.key); break;
            case 'libTextUI': showTextUI(data); break;
            case 'libClipboard': copyText(data.text); break;
            case 'libClose':
                if (modalState && modalState.id === data.id) closeModal();
                stopProgress();
                if (skill && skill.id === data.id) {
                    cancelAnimationFrame(skill.raf);
                    skill = null;
                    skillWrap.classList.add('hidden');
                }
                break;
            case 'updateData': break; // legacy panel data, no-op
            case 'playSound':
                if (window.OxSecureSounds) window.OxSecureSounds.play(data.soundName || 'default');
                break;
        }
    });

    post('uiReady', { ready: true });
})();
