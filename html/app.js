/* global React, ReactDOM */
(() => {
    const { useEffect, useRef, useState } = React;

    const DEFAULT_CONFIG = {
        ui: {},
        action: { maxVisible: 5, duration: 7500, defaultType: 'purple' },
        payment: { duration: 12000, currency: 'Ft', showClubLine: true, clubLabel: 'RealRPG Club' },
        chat: {
            placeholder: 'Írj üzenetet vagy parancsot...',
            hint: 'ENTER küldés  •  ESC bezárás  •  /parancs',
            maxLength: 180,
            suggestions: []
        },
        overhead: {
            bubbleWidth: 335,
            avatar: true
        }
    };

    const resourceName = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'realrpg_chat';

    function postNui(name, data) {
        fetch(`https://${resourceName}/${name}`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json; charset=UTF-8' },
            body: JSON.stringify(data || {})
        }).catch(() => {});
    }

    function applyUiVars(ui, chat) {
        const root = document.documentElement;
        const uiPairs = {
            actionLeft: '--action-left',
            actionRight: '--action-right',
            actionTop: '--action-top',
            actionWidth: '--action-width',
            paymentLeft: '--payment-left',
            paymentTop: '--payment-top',
            paymentWidth: '--payment-width',
            fontFamily: '--font-family'
        };
        Object.keys(uiPairs).forEach((key) => {
            if (ui && ui[key]) root.style.setProperty(uiPairs[key], ui[key]);
        });

        const chatPairs = {
            left: '--chat-left',
            top: '--chat-top',
            bottom: '--chat-bottom',
            width: '--chat-width'
        };
        Object.keys(chatPairs).forEach((key) => {
            if (chat && chat[key]) root.style.setProperty(chatPairs[key], chat[key]);
        });
    }

    function numberFormat(value) {
        const n = Number(value || 0);
        return n.toLocaleString('hu-HU').replace(/\u00a0/g, ' ');
    }

    const PANEL_TYPES = new Set(['admin', 'system', 'kick', 'jail', 'punishment', 'inventory', 'error', 'warning', 'wait', 'success', 'findly']);

    function cleanType(type) {
        const value = String(type || '').toLowerCase();
        if (value === 'admin' || value === 'staff') return 'admin';
        if (value === 'jail' || value === 'adminjail') return 'jail';
        if (value === 'kick' || value === 'ban' || value === 'punishment') return value === 'ban' ? 'punishment' : value;
        if (value === 'inventory' || value === 'inv' || value === 'storage') return 'inventory';
        if (value === 'error' || value === 'danger') return 'error';
        if (value === 'warning' || value === 'warn') return 'warning';
        if (value === 'wait' || value === 'cooldown') return 'wait';
        if (value === 'success') return 'success';
        if (value === 'findly') return 'findly';
        if (value === 'system' || value === 'notice' || value === 'map' || value === 'phone' || value === 'border' || value === 'airborder') return 'system';
        if (value === 'pink' || value === 'sms') return 'pink';
        if (value === 'red' || value === 'do') return 'red';
        if (value === 'ooc' || value === 'b') return 'ooc';
        return 'purple';
    }

    function isPanelType(type) {
        return PANEL_TYPES.has(type);
    }

    function defaultPanelIcon(type) {
        if (type === 'admin' || type === 'jail') return 'assets/admin.svg';
        if (type === 'kick' || type === 'punishment') return 'assets/kick.svg';
        if (type === 'inventory' || type === 'error') return 'assets/inventory.svg';
        if (type === 'wait' || type === 'warning') return 'assets/wait.svg';
        if (type === 'success') return 'assets/success.svg';
        return 'assets/phone.svg';
    }

    function renderRichText(item) {
        const segments = Array.isArray(item.segments) ? item.segments : null;
        if (segments && segments.length > 0) {
            return segments.map((segment, index) => {
                if (typeof segment === 'string') return segment;
                const text = segment && segment.text !== undefined ? String(segment.text) : '';
                const cls = segment.className || segment.class || null;
                const style = segment.color ? { color: segment.color } : undefined;
                return React.createElement('span', {
                    key: index,
                    className: cls ? `rich-${cls}` : undefined,
                    style
                }, text);
            });
        }

        return item.text || '';
    }

    function ActionMessage({ item }) {
        const type = cleanType(item.type);
        const side = item.avatarSide === 'left' ? 'left' : 'right';
        const cls = `action-row type-${type} avatar-${side}${item.removing ? ' removing' : ''}`;

        if (isPanelType(type)) {
            return React.createElement('div', { className: cls },
                React.createElement('div', { className: `action-panel-icon action-${type}-icon` },
                    React.createElement('img', { src: item.icon || defaultPanelIcon(type), alt: '' })
                ),
                React.createElement('div', { className: 'action-bubble' }, renderRichText(item))
            );
        }

        return React.createElement('div', { className: cls },
            React.createElement('div', { className: 'action-bubble' }, renderRichText(item)),
            React.createElement(AvatarCircle, { src: item.avatar, className: 'action-avatar' })
        );
    }

    // Kör avatar, ami az esetleges betöltési hibát (pl. törött nui-img:// textúra) csendben
    // fallback stílusra váltja, helyette nem hagy törött <img> ikont.
    function AvatarCircle({ src, className }) {
        const [failed, setFailed] = useState(false);

        useEffect(() => {
            setFailed(false);
        }, [src]);

        const showImage = Boolean(src) && !failed;

        return React.createElement('div', { className: `${className}${showImage ? '' : ' fallback'}` },
            showImage ? React.createElement('img', {
                src,
                alt: '',
                onError: () => setFailed(true)
            }) : null
        );
    }

    function OverheadMessage({ item, config }) {
        const type = cleanType(item.type);
        const width = Number(item.width || config.bubbleWidth || 335);
        const scale = Number(item.scale || 1);
        const left = `${Number(item.x || 0) * 100}vw`;
        const top = `${Number(item.y || 0) * 100}vh`;
        const showAvatar = Boolean(item.avatar && config.avatar !== false);

        return React.createElement('div', {
            className: `overhead-row type-${type}${showAvatar ? ' has-avatar' : ''}`,
            style: {
                left,
                top,
                width: `${width}px`,
                transform: `translate(-50%, -100%) scale(${scale})`,
                zIndex: Math.round(1000 - Number(item.distance || 0))
            }
        },
            React.createElement('div', { className: 'overhead-bubble' }, item.text || ''),
            showAvatar ? React.createElement(AvatarCircle, { src: item.avatar, className: 'overhead-avatar' }) : null
        );
    }

    function PaymentCard({ data }) {
        if (!data) return null;
        const currency = data.currency || 'Ft';
        const showClub = data.showClubLine !== false;
        const cls = `payment-wrap${data.removing ? ' removing' : ''}`;

        return React.createElement('div', { className: cls },
            React.createElement('div', { className: 'payment-icon' },
                React.createElement('img', { src: 'assets/people.svg', alt: '' })
            ),
            React.createElement('div', { className: 'payment-card' },
                React.createElement('div', { className: 'payment-header' },
                    React.createElement('span', { className: 'name' }, data.sender || 'Ismeretlen'),
                    React.createElement('span', null, 'adott neked'),
                    React.createElement('span', { className: 'amount' }, `${numberFormat(data.amount)} ${currency}`),
                    React.createElement('span', null, 'összeget.')
                ),
                React.createElement('div', { className: 'payment-head-sep' }),
                React.createElement('div', { className: 'payment-lines' },
                    React.createElement('div', null,
                        'Adó: ', React.createElement('b', { className: 'red' }, `${numberFormat(data.tax)} ${currency}`)
                    ),
                    showClub ? React.createElement('div', null,
                        `${data.clubLabel || 'RealRPG Club'} adókedvezmény (${Number(data.discountPercent || 0)}%): `,
                        React.createElement('b', { className: 'green' }, `-${numberFormat(data.discount)} ${currency}`)
                    ) : null,
                    React.createElement('div', null,
                        'Levont adó: ', React.createElement('b', { className: 'red' }, `${numberFormat(data.finalTax)} ${currency}`)
                    )
                ),
                React.createElement('div', { className: 'payment-sep' }),
                React.createElement('div', { className: 'payment-footer' },
                    'Kaptál ', React.createElement('b', { className: 'green' }, `${numberFormat(data.received)} ${currency}`), ' összeget.'
                )
            )
        );
    }

    function ChatInput({ open, config, value, setValue, onSubmit, onClose, history, setHistory }) {
        const inputRef = useRef(null);
        const historyIndex = useRef(null);
        const [selectedSuggestion, setSelectedSuggestion] = useState(0);

        const commands = Array.isArray(config.suggestions) ? config.suggestions : [];
        const trimmedValue = String(value || '');
        const slashMode = trimmedValue.startsWith('/');
        const token = slashMode ? trimmedValue.slice(1).split(/\s+/)[0].toLowerCase() : '';
        const filteredSuggestions = slashMode ? commands
            .filter((cmd) => {
                const name = String(cmd.name || '').replace(/^\//, '').toLowerCase();
                return token === '' || name.startsWith(token) || name.includes(token);
            })
            .slice(0, Number(config.maxSuggestions || 6)) : [];

        useEffect(() => {
            if (open) {
                historyIndex.current = null;
                setSelectedSuggestion(0);
                setTimeout(() => {
                    if (inputRef.current) inputRef.current.focus();
                }, 25);
            }
        }, [open]);

        useEffect(() => {
            setSelectedSuggestion(0);
        }, [token, open]);

        if (!open) return null;

        const submit = () => {
            const message = String(value || '').trim();
            if (message) {
                setHistory((current) => [message, ...current.filter((item) => item !== message)].slice(0, 20));
            }
            setValue('');
            onSubmit(message);
        };

        const applySuggestion = (cmd) => {
            if (!cmd || !cmd.name) return;
            const commandName = String(cmd.name || '').replace(/^\//, '');
            const firstParam = Array.isArray(cmd.params) && cmd.params[0] && cmd.params[0].name
                ? ` [${cmd.params[0].name}]`
                : ' ';
            setValue(`/${commandName}${firstParam}`);
            setTimeout(() => {
                if (inputRef.current) {
                    inputRef.current.focus();
                    const valueLength = inputRef.current.value.length;
                    inputRef.current.setSelectionRange(valueLength, valueLength);
                }
            }, 0);
        };

        const handleKeyDown = (event) => {
            if (slashMode && filteredSuggestions.length > 0) {
                if (event.key === 'ArrowUp') {
                    event.preventDefault();
                    setSelectedSuggestion((current) => (current - 1 + filteredSuggestions.length) % filteredSuggestions.length);
                    return;
                }
                if (event.key === 'ArrowDown') {
                    event.preventDefault();
                    setSelectedSuggestion((current) => (current + 1) % filteredSuggestions.length);
                    return;
                }
                if (event.key === 'Tab') {
                    event.preventDefault();
                    applySuggestion(filteredSuggestions[selectedSuggestion] || filteredSuggestions[0]);
                    return;
                }
            }

            if (event.key === 'Enter') {
                event.preventDefault();
                submit();
                return;
            }
            if (event.key === 'Escape') {
                event.preventDefault();
                setValue('');
                onClose();
                return;
            }
            if (event.key === 'ArrowUp' && history.length > 0) {
                event.preventDefault();
                const nextIndex = historyIndex.current === null ? 0 : Math.min(historyIndex.current + 1, history.length - 1);
                historyIndex.current = nextIndex;
                setValue(history[nextIndex] || '');
                return;
            }
            if (event.key === 'ArrowDown' && history.length > 0) {
                event.preventDefault();
                if (historyIndex.current === null) return;
                const nextIndex = historyIndex.current - 1;
                if (nextIndex < 0) {
                    historyIndex.current = null;
                    setValue('');
                } else {
                    historyIndex.current = nextIndex;
                    setValue(history[nextIndex] || '');
                }
            }
        };

        const renderParams = (cmd) => {
            if (!Array.isArray(cmd.params) || cmd.params.length === 0) return null;
            return React.createElement('span', { className: 'suggestion-params' },
                ' ', cmd.params.map((param) => `<${param.name || 'Érték'}>`).join(' ')
            );
        };

        return React.createElement('div', { className: 'chat-input-wrap' },
            React.createElement('div', { className: 'chat-input-box' },
                React.createElement('div', { className: 'chat-input-prefix' }, slashMode ? '/' : 'CHAT'),
                React.createElement('input', {
                    ref: inputRef,
                    className: 'chat-input',
                    value,
                    maxLength: Number(config.maxLength || 180),
                    placeholder: config.placeholder || DEFAULT_CONFIG.chat.placeholder,
                    onChange: (event) => setValue(event.target.value),
                    onKeyDown: handleKeyDown,
                    spellCheck: false,
                    autoComplete: 'off'
                }),
                React.createElement('button', {
                    className: 'chat-send-button',
                    type: 'button',
                    onClick: submit,
                    tabIndex: -1
                }, '➤')
            ),
            filteredSuggestions.length > 0 ? React.createElement('div', { className: 'command-suggestions' },
                filteredSuggestions.map((cmd, index) => React.createElement('div', {
                    key: `${cmd.name}-${index}`,
                    className: `command-suggestion${index === selectedSuggestion ? ' active' : ''}`,
                    onMouseDown: (event) => {
                        event.preventDefault();
                        applySuggestion(cmd);
                    },
                    onMouseEnter: () => setSelectedSuggestion(index)
                },
                    React.createElement('div', { className: 'suggestion-command' },
                        `/${String(cmd.name || '').replace(/^\//, '')}`,
                        renderParams(cmd)
                    ),
                    cmd.help ? React.createElement('div', { className: 'suggestion-help' }, cmd.help) : null
                ))
            ) : null,
            React.createElement('div', { className: 'chat-input-hint' }, config.hint || DEFAULT_CONFIG.chat.hint)
        );
    }

    function App() {
        const [config, setConfig] = useState(DEFAULT_CONFIG);
        const [messages, setMessages] = useState([]);
        const [overhead, setOverhead] = useState([]);
        const [payment, setPayment] = useState(null);
        const [inputOpen, setInputOpen] = useState(false);
        const [inputValue, setInputValue] = useState('');
        const [history, setHistory] = useState([]);
        const timers = useRef({});
        const paymentTimer = useRef(null);
        const configRef = useRef(DEFAULT_CONFIG);

        useEffect(() => {
            configRef.current = config;
        }, [config]);

        const removeMessage = (id) => {
            setMessages((current) => current.map((m) => m.id === id ? { ...m, removing: true } : m));
            setTimeout(() => {
                setMessages((current) => current.filter((m) => m.id !== id));
                delete timers.current[id];
            }, 220);
        };

        const addMessage = (data) => {
            const cfg = configRef.current;
            const id = `${Date.now()}-${Math.random().toString(16).slice(2)}`;
            const item = {
                id,
                type: data.type || cfg.action.defaultType,
                text: data.text || '',
                avatar: data.avatar || null,
                avatarSide: data.avatarSide || data.side || null,
                icon: data.icon || null,
                segments: Array.isArray(data.segments) ? data.segments : null
            };
            const maxVisible = Number(cfg.action.maxVisible || 5);
            const duration = Number(data.duration || cfg.action.duration || 7500);

            setMessages((current) => [item, ...current].slice(0, maxVisible));
            timers.current[id] = setTimeout(() => removeMessage(id), duration);
        };

        const showPayment = (data) => {
            const cfg = configRef.current;
            if (paymentTimer.current) clearTimeout(paymentTimer.current);
            setPayment({ ...(data || {}), removing: false });
            const duration = Number(data.duration || cfg.payment.duration || 12000);
            paymentTimer.current = setTimeout(() => {
                setPayment((current) => current ? { ...current, removing: true } : null);
                setTimeout(() => setPayment(null), 220);
            }, duration);
        };

        useEffect(() => {
            const listener = (event) => {
                const payload = event.data || {};
                const action = payload.action;
                const data = payload.data || {};

                if (action === 'config') {
                    const merged = {
                        ...DEFAULT_CONFIG,
                        ...data,
                        ui: { ...DEFAULT_CONFIG.ui, ...(data.ui || {}) },
                        action: { ...DEFAULT_CONFIG.action, ...(data.action || {}) },
                        payment: { ...DEFAULT_CONFIG.payment, ...(data.payment || {}) },
                        chat: { ...DEFAULT_CONFIG.chat, ...(data.chat || {}) },
                        overhead: { ...DEFAULT_CONFIG.overhead, ...(data.overhead || {}) }
                    };
                    configRef.current = merged;
                    setConfig(merged);
                    applyUiVars(merged.ui, merged.chat);
                    return;
                }

                if (action === 'setSuggestions') {
                    setConfig((current) => ({
                        ...current,
                        chat: {
                            ...current.chat,
                            suggestions: Array.isArray(data.suggestions) ? data.suggestions : []
                        }
                    }));
                    return;
                }

                if (action === 'addActionMessage') addMessage(data);
                if (action === 'showPayment') showPayment(data);
                if (action === 'setOverheadMessages') setOverhead(Array.isArray(data.items) ? data.items : []);
                if (action === 'openInput') setInputOpen(true);
                if (action === 'closeInput') setInputOpen(false);
                if (action === 'clear') {
                    Object.values(timers.current).forEach(clearTimeout);
                    timers.current = {};
                    if (paymentTimer.current) clearTimeout(paymentTimer.current);
                    setMessages([]);
                    setOverhead([]);
                    setPayment(null);
                }
            };

            window.addEventListener('message', listener);
            postNui('ready');
            return () => window.removeEventListener('message', listener);
        }, []);

        const submitChat = (message) => {
            setInputOpen(false);
            postNui('chatSubmit', { message });
        };

        const closeChat = () => {
            setInputOpen(false);
            postNui('chatClose');
        };

        return React.createElement('div', { className: 'chat-layer' },
            React.createElement('div', { className: 'overhead-layer' },
                overhead.map((item) => React.createElement(OverheadMessage, { key: item.id, item, config: config.overhead }))
            ),
            React.createElement('div', { className: 'action-stack' },
                messages.map((item) => React.createElement(ActionMessage, { key: item.id, item }))
            ),
            React.createElement(PaymentCard, { data: payment }),
            React.createElement(ChatInput, {
                open: inputOpen,
                config: config.chat,
                value: inputValue,
                setValue: setInputValue,
                onSubmit: submitChat,
                onClose: closeChat,
                history,
                setHistory
            })
        );
    }

    ReactDOM.createRoot(document.getElementById('root')).render(React.createElement(App));
})();
