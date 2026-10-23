/**
 * Enterprise GST Calculator Engine - Multi-Page Compatible
 * Compliant with CBIC & GST Council of India specifications
 */

// Common HSN/SAC Database
const HSN_DATABASE = [
    { code: "998313", name: "IT & Software Consulting", category: "Services", rate: 18, desc: "Software development, maintenance, and technical consultancy" },
    { code: "998311", name: "Management & Business Consulting", category: "Services", rate: 18, desc: "Strategic advice, advisory, and corporate support" },
    { code: "998211", name: "Legal Advisory Services", category: "Services", rate: 18, desc: "Advocates & legal consultation (Reverse Charge applicable)" },
    { code: "996331", name: "Restaurant Services (Non-AC/AC)", category: "Services", rate: 5, desc: "Standalone restaurants without ITC benefit" },
    { code: "996311", name: "Hotel Room Tariff (₹1,001 - ₹7,500)", category: "Services", rate: 12, desc: "Standard commercial hotel lodging per day" },
    { code: "996312", name: "Hotel Room Tariff (> ₹7,500/night)", category: "Services", rate: 18, desc: "Luxury accommodation & 5-star hotel lodging" },
    { code: "7113", name: "Gold & Diamond Jewelry", category: "Goods", rate: 3, desc: "Precious jewelry articles & handcrafted gold" },
    { code: "8517", name: "Smartphones & Mobile Devices", category: "Goods", rate: 18, desc: "Cellular phones, transceivers & wireless gadgets" },
    { code: "8471", name: "Laptops, Computers & Tablets", category: "Goods", rate: 18, desc: "Automatic data processing machines & peripherals" },
    { code: "6203", name: "Apparel & Garments (Sale Value > ₹1k)", category: "Goods", rate: 12, desc: "Men's, women's & children's suits, jackets, dresses" },
    { code: "6204", name: "Apparel & Garments (Sale Value ≤ ₹1k)", category: "Goods", rate: 5, desc: "Affordable clothing items & cotton garments" },
    { code: "0401", name: "Fresh Milk & Curd (Unbranded)", category: "Goods", rate: 0, desc: "Fresh unpasteurized dairy, curd, and lassi" },
    { code: "0701", name: "Fresh Vegetables & Potatoes", category: "Goods", rate: 0, desc: "Fresh or chilled produce without brand/container" },
    { code: "1006", name: "Branded Packaged Rice & Cereals", category: "Goods", rate: 5, desc: "Pre-packaged and labelled staple grains" },
    { code: "8703", name: "Motor Cars & SUVs", category: "Goods", rate: 28, desc: "Passenger motor vehicles (plus applicable Compensation Cess)" },
    { code: "8415", name: "Air Conditioners & Refrigerators", category: "Goods", rate: 28, desc: "Consumer electronics, compressors and cooling appliances" },
    { code: "996511", name: "Goods Transport Agency (GTA)", category: "Services", rate: 5, desc: "Road freight under 5% without ITC or 12% with ITC" },
    { code: "3004", name: "Essential Medicines & Insulin", category: "Goods", rate: 5, desc: "Lifesaving formulations, diagnostic test kits" }
];

// App State
let calcState = {
    mode: 'add', // 'add' = exclusive to inclusive, 'remove' = inclusive to exclusive
    amount: 10000,
    rate: 18,
    txType: 'intra' // 'intra' = CGST+SGST, 'inter' = IGST
};

// DOM Elements
const amountInput = document.getElementById('amountInput');
const amountWords = document.getElementById('amountWords');
const slabButtons = document.querySelectorAll('.slab-btn');
const customRateInput = document.getElementById('customRateInput');
const modeTabs = document.querySelectorAll('.mode-tab-btn');
const txRadios = document.querySelectorAll('input[name="txType"]');
const txOptions = document.querySelectorAll('.tx-option');

// Output Elements
const displayTaxable = document.getElementById('displayTaxable');
const displayRate = document.getElementById('displayRate');
const displayGstTotal = document.getElementById('displayGstTotal');
const displayGross = document.getElementById('displayGross');
const grossLabel = document.getElementById('grossLabel');
const taxableLabel = document.getElementById('taxableLabel');

// Split Tax Elements
const taxSplitItems = document.getElementById('taxSplitItems');
const cgstPill = document.getElementById('cgstPill');
const sgstPill = document.getElementById('sgstPill');
const igstPill = document.getElementById('igstPill');
const cgstRateText = document.getElementById('cgstRateText');
const sgstRateText = document.getElementById('sgstRateText');
const igstRateText = document.getElementById('igstRateText');
const cgstVal = document.getElementById('cgstVal');
const sgstVal = document.getElementById('sgstVal');
const igstVal = document.getElementById('igstVal');

// Formula Display Elements
const formulaStep1 = document.getElementById('formulaStep1');
const formulaStep2 = document.getElementById('formulaStep2');

// Comparison Table Body
const slabsTableBody = document.getElementById('slabsTableBody');

// Currency & Number Helpers
function formatINR(val) {
    if (isNaN(val) || val === null) return "₹0.00";
    return "₹" + Number(val).toLocaleString('en-IN', {
        minimumFractionDigits: 2,
        maximumFractionDigits: 2
    });
}

// Convert Number to Words (Indian Numbering System: Lakhs, Crores)
function numberToWordsINR(num) {
    if (isNaN(num) || num <= 0) return "";
    num = Math.floor(num);
    if (num > 999999999) return "Amount exceeds Indian standard wording";

    const a = ['', 'One', 'Two', 'Three', 'Four', 'Five', 'Six', 'Seven', 'Eight', 'Nine', 'Ten', 
               'Eleven', 'Twelve', 'Thirteen', 'Fourteen', 'Fifteen', 'Sixteen', 'Seventeen', 'Eighteen', 'Nineteen'];
    const b = ['', '', 'Twenty', 'Thirty', 'Forty', 'Fifty', 'Sixty', 'Seventy', 'Eighty', 'Ninety'];

    function inWords(n) {
        if (n === 0) return '';
        if (n < 20) return a[n] + ' ';
        if (n < 100) return b[Math.floor(n / 10)] + (n % 10 !== 0 ? ' ' + a[n % 10] : '') + ' ';
        if (n < 1000) return a[Math.floor(n / 100)] + ' Hundred ' + inWords(n % 100);
        if (n < 100000) return inWords(Math.floor(n / 1000)) + 'Thousand ' + inWords(n % 1000);
        if (n < 10000000) return inWords(Math.floor(n / 100000)) + 'Lakh ' + inWords(n % 100000);
        return inWords(Math.floor(n / 10000000)) + 'Crore ' + inWords(n % 10000000);
    }

    const words = inWords(num).trim();
    return words ? words + ' Rupees Only' : '';
}

// Core Calculation Function
function recalculate() {
    if (!amountInput) return;

    const rawVal = parseFloat(amountInput.value) || 0;
    calcState.amount = rawVal;
    
    // Update Amount in Words
    if (amountWords) {
        if (rawVal > 0) {
            amountWords.textContent = `₹ ${numberToWordsINR(rawVal)}`;
        } else {
            amountWords.textContent = "";
        }
    }

    const rate = calcState.rate;
    let netAmount = 0;
    let gstAmount = 0;
    let grossAmount = 0;

    if (calcState.mode === 'add') {
        // Exclusive to Inclusive
        netAmount = rawVal;
        gstAmount = (netAmount * rate) / 100;
        grossAmount = netAmount + gstAmount;

        if (taxableLabel) taxableLabel.textContent = "Net Taxable Base:";
        if (grossLabel) grossLabel.textContent = "Total Gross Amount (Payable):";
    } else {
        // Inclusive to Exclusive (Remove GST)
        grossAmount = rawVal;
        netAmount = grossAmount / (1 + (rate / 100));
        gstAmount = grossAmount - netAmount;

        if (taxableLabel) taxableLabel.textContent = "Original Pre-Tax Base:";
        if (grossLabel) grossLabel.textContent = "Total Invoice Amount:";
    }

    // Display Main Figures
    if (displayTaxable) displayTaxable.textContent = formatINR(netAmount);
    if (displayRate) displayRate.textContent = `${rate}%`;
    if (displayGstTotal) displayGstTotal.textContent = formatINR(gstAmount);
    if (displayGross) displayGross.textContent = formatINR(grossAmount);

    // Intra vs Inter State Tax Split
    if (cgstPill && sgstPill && igstPill) {
        if (calcState.txType === 'intra') {
            cgstPill.style.display = 'block';
            sgstPill.style.display = 'block';
            igstPill.style.display = 'none';

            const halfRate = (rate / 2).toFixed(2).replace(/\.00$/, '');
            const halfGst = gstAmount / 2;

            if (cgstRateText) cgstRateText.textContent = `(${halfRate}%)`;
            if (sgstRateText) sgstRateText.textContent = `(${halfRate}%)`;
            if (cgstVal) cgstVal.textContent = formatINR(halfGst);
            if (sgstVal) sgstVal.textContent = formatINR(halfGst);
        } else {
            cgstPill.style.display = 'none';
            sgstPill.style.display = 'none';
            igstPill.style.display = 'block';

            if (igstRateText) igstRateText.textContent = `(${rate}%)`;
            if (igstVal) igstVal.textContent = formatINR(gstAmount);
        }
    }

    // Update Live Formula Box
    updateFormulaBox(netAmount, gstAmount, grossAmount, rate);

    // Update Comparison Matrix Table
    updateComparisonTable(rawVal, calcState.mode, calcState.txType);
}

// Update Formula Walkthrough
function updateFormulaBox(net, gst, gross, rate) {
    if (!formulaStep1 || !formulaStep2) return;
    if (calcState.mode === 'add') {
        formulaStep1.innerHTML = `GST Amount = (₹${net.toLocaleString('en-IN', {maximumFractionDigits: 2})} × ${rate}%) / 100 = <strong>₹${gst.toLocaleString('en-IN', {maximumFractionDigits: 2})}</strong>`;
        formulaStep2.innerHTML = `Total Invoice Price = ₹${net.toLocaleString('en-IN', {maximumFractionDigits: 2})} + ₹${gst.toLocaleString('en-IN', {maximumFractionDigits: 2})} = <strong>₹${gross.toLocaleString('en-IN', {maximumFractionDigits: 2})}</strong>`;
    } else {
        formulaStep1.innerHTML = `Taxable Value = ₹${gross.toLocaleString('en-IN', {maximumFractionDigits: 2})} × (100 / (100 + ${rate})) = <strong>₹${net.toLocaleString('en-IN', {maximumFractionDigits: 2})}</strong>`;
        formulaStep2.innerHTML = `GST Deducted = ₹${gross.toLocaleString('en-IN', {maximumFractionDigits: 2})} - ₹${net.toLocaleString('en-IN', {maximumFractionDigits: 2})} = <strong>₹${gst.toLocaleString('en-IN', {maximumFractionDigits: 2})}</strong>`;
    }
}

// Update Multi-Slab Comparison Table
function updateComparisonTable(baseVal, mode, txType) {
    if (!slabsTableBody) return;
    const slabs = [0, 3, 5, 12, 18, 28];
    slabsTableBody.innerHTML = '';

    slabs.forEach(slab => {
        let net = 0, gst = 0, gross = 0;
        if (mode === 'add') {
            net = baseVal;
            gst = (net * slab) / 100;
            gross = net + gst;
        } else {
            gross = baseVal;
            net = gross / (1 + (slab / 100));
            gst = gross - net;
        }

        let splitStr = '';
        if (txType === 'intra') {
            const half = gst / 2;
            splitStr = `CGST: ${formatINR(half)}<br><small style="color:var(--text-muted)">SGST: ${formatINR(half)}</small>`;
        } else {
            splitStr = `IGST: ${formatINR(gst)}`;
        }

        const isCurrent = (slab === calcState.rate);
        const tr = document.createElement('tr');
        if (isCurrent) {
            tr.style.backgroundColor = 'var(--primary-light)';
            tr.style.fontWeight = 'bold';
        }

        tr.innerHTML = `
            <td><span class="slab-badge badge-${slab}">${slab}%</span> ${isCurrent ? '★' : ''}</td>
            <td>${formatINR(net)}</td>
            <td style="color: var(--primary); font-weight: 700;">${formatINR(gst)}</td>
            <td>${splitStr}</td>
            <td><strong>${formatINR(gross)}</strong></td>
        `;
        slabsTableBody.appendChild(tr);
    });
}

// Event Listeners for UI Controls
if (amountInput) {
    amountInput.addEventListener('input', recalculate);
}

// Mode Tabs (Add vs Remove GST)
if (modeTabs) {
    modeTabs.forEach(tab => {
        tab.addEventListener('click', () => {
            modeTabs.forEach(t => t.classList.remove('active'));
            tab.classList.add('active');
            calcState.mode = tab.dataset.mode;
            recalculate();
        });
    });
}

// Slab Buttons
if (slabButtons) {
    slabButtons.forEach(btn => {
        btn.addEventListener('click', () => {
            slabButtons.forEach(b => b.classList.remove('active'));
            btn.classList.add('active');
            const rate = parseFloat(btn.dataset.rate);
            calcState.rate = rate;
            if (customRateInput) customRateInput.value = '';
            recalculate();
        });
    });
}

// Custom Rate Input
if (customRateInput) {
    customRateInput.addEventListener('input', () => {
        const val = parseFloat(customRateInput.value);
        if (!isNaN(val) && val >= 0) {
            slabButtons.forEach(b => b.classList.remove('active'));
            calcState.rate = val;
            recalculate();
        }
    });
}

// Transaction Type Radios & Options
if (txOptions) {
    txOptions.forEach(opt => {
        opt.addEventListener('click', () => {
            txOptions.forEach(o => o.classList.remove('active'));
            opt.classList.add('active');
            const radio = opt.querySelector('input[type="radio"]');
            if (radio) {
                radio.checked = true;
                calcState.txType = radio.value;
                recalculate();
            }
        });
    });
}

// Copy Summary Action
const copyBtn = document.getElementById('copySummaryBtn');
if (copyBtn) {
    copyBtn.addEventListener('click', () => {
        const rawVal = parseFloat(amountInput ? amountInput.value : 0) || 0;
        const rate = calcState.rate;
        const modeText = calcState.mode === 'add' ? 'Exclusive (+GST)' : 'Inclusive (GST Included)';
        const txText = calcState.txType === 'intra' ? 'Intra-State (CGST + SGST)' : 'Inter-State (IGST)';
        
        let text = `==============================\n`;
        text += `GST CALCULATION STATEMENT\n`;
        text += `National GST Calculation Portal\n`;
        text += `Compliant with CBIC & GST Council of India\n`;
        text += `==============================\n`;
        text += `Mode: ${modeText}\n`;
        text += `Transaction Type: ${txText}\n`;
        text += `GST Rate Slab: ${rate}%\n`;
        text += `------------------------------\n`;
        if (displayTaxable) text += `Taxable Base Value: ${displayTaxable.textContent}\n`;
        if (displayGstTotal) text += `Total GST Amount:   ${displayGstTotal.textContent}\n`;
        if (calcState.txType === 'intra') {
            if (cgstVal) text += `  • CGST (${(rate/2).toFixed(2)}%): ${cgstVal.textContent}\n`;
            if (sgstVal) text += `  • SGST (${(rate/2).toFixed(2)}%): ${sgstVal.textContent}\n`;
        } else {
            if (igstVal) text += `  • IGST (${rate}%):        ${igstVal.textContent}\n`;
        }
        text += `------------------------------\n`;
        if (displayGross) text += `Total Gross Amount: ${displayGross.textContent}\n`;
        if (amountWords) text += `Amount in Words:    ${amountWords.textContent}\n`;
        text += `==============================\n`;
        text += `Computed via Online GST Calculator India.`;

        navigator.clipboard.writeText(text).then(() => {
            const origText = copyBtn.innerHTML;
            copyBtn.innerHTML = `✓ Copied to Clipboard!`;
            copyBtn.style.backgroundColor = 'var(--success)';
            setTimeout(() => {
                copyBtn.innerHTML = origText;
                copyBtn.style.backgroundColor = '';
            }, 2000);
        }).catch(err => {
            alert("Summary copied to clipboard!");
        });
    });
}

// Print Tax Invoice
const printBtn = document.getElementById('printInvoiceBtn');
if (printBtn) {
    printBtn.addEventListener('click', () => {
        window.print();
    });
}

// Dark/Light Theme Switcher
const themeToggle = document.getElementById('themeToggle');
if (!themeToggle) {
    document.documentElement.removeAttribute('data-theme');
} else {
    const savedTheme = localStorage.getItem('gst_calculator_theme') || 'light';
    document.documentElement.setAttribute('data-theme', savedTheme);
    updateThemeIcon(savedTheme);

    themeToggle.addEventListener('click', () => {
        const currentTheme = document.documentElement.getAttribute('data-theme');
        const newTheme = currentTheme === 'dark' ? 'light' : 'dark';
        document.documentElement.setAttribute('data-theme', newTheme);
        localStorage.setItem('gst_calculator_theme', newTheme);
        updateThemeIcon(newTheme);
    });

    function updateThemeIcon(theme) {
        if (theme === 'dark') {
            themeToggle.innerHTML = `☀️`;
            themeToggle.setAttribute('title', 'Switch to Light Mode');
        } else {
            themeToggle.innerHTML = `🌙`;
            themeToggle.setAttribute('title', 'Switch to Dark Mode');
        }
    }
}

// HSN Directory Search and Render
const hsnSearchInput = document.getElementById('hsnSearchInput');
const hsnResultsContainer = document.getElementById('hsnResults');

function renderHsnList(items) {
    if (!hsnResultsContainer) return;
    hsnResultsContainer.innerHTML = '';
    if (items.length === 0) {
        hsnResultsContainer.innerHTML = `<div style="grid-column: 1/-1; text-align: center; color: var(--text-muted); padding: 1.5rem;">No matching HSN or SAC codes found. Try searching by item name like "Laptop", "Consulting", or "Gold".</div>`;
        return;
    }

    items.forEach(item => {
        const card = document.createElement('div');
        card.className = 'hsn-item-card';
        card.innerHTML = `
            <div class="hsn-item-top">
                <span class="hsn-code">${item.code}</span>
                <span class="slab-badge badge-${item.rate}">${item.rate}% GST</span>
            </div>
            <div class="hsn-name">${item.name}</div>
            <div class="hsn-desc">${item.desc}</div>
            <button class="btn-secondary" style="width: 100%; margin-top: 0.75rem; padding: 0.35rem 0.5rem; font-size: 0.8125rem; justify-content: center;">
                Use ${item.rate}% in Calculator →
            </button>
        `;

        card.querySelector('button').addEventListener('click', () => {
            const calcWrapper = document.getElementById('calculatorWrapper');
            if (calcWrapper) {
                let matchedBtn = null;
                if (slabButtons) {
                    slabButtons.forEach(b => {
                        if (parseFloat(b.dataset.rate) === item.rate) {
                            matchedBtn = b;
                        }
                    });
                }

                if (matchedBtn) {
                    matchedBtn.click();
                } else if (customRateInput) {
                    if (slabButtons) slabButtons.forEach(b => b.classList.remove('active'));
                    customRateInput.value = item.rate;
                    calcState.rate = item.rate;
                    recalculate();
                }

                calcWrapper.scrollIntoView({ behavior: 'smooth' });
            } else {
                // If on a separate page without calculator, navigate to index.html with rate
                window.location.href = `index.html?rate=${item.rate}#calculatorWrapper`;
            }
        });

        hsnResultsContainer.appendChild(card);
    });
}

if (hsnSearchInput) {
    hsnSearchInput.addEventListener('input', (e) => {
        const q = e.target.value.toLowerCase().trim();
        if (!q) {
            renderHsnList(HSN_DATABASE);
            return;
        }
        const filtered = HSN_DATABASE.filter(item => 
            item.name.toLowerCase().includes(q) ||
            item.code.toLowerCase().includes(q) ||
            item.desc.toLowerCase().includes(q) ||
            item.category.toLowerCase().includes(q) ||
            item.rate.toString().includes(q)
        );
        renderHsnList(filtered);
    });
}

// FAQ Accordion Logic
function initFaqAccordion() {
    document.querySelectorAll('.faq-question').forEach(button => {
        if (button.dataset.faqInitialized) return;
        button.dataset.faqInitialized = 'true';
        button.addEventListener('click', () => {
            const faqItem = button.parentElement;
            const isActive = faqItem.classList.contains('active');
            
            document.querySelectorAll('.faq-item').forEach(item => {
                item.classList.remove('active');
            });

            if (!isActive) {
                faqItem.classList.add('active');
            }
        });
    });
}
initFaqAccordion();

// URL Query Param Support (e.g. index.html?rate=12)
function checkUrlParams() {
    const urlParams = new URLSearchParams(window.location.search);
    const rateParam = parseFloat(urlParams.get('rate'));
    if (!isNaN(rateParam) && rateParam >= 0) {
        calcState.rate = rateParam;
        if (slabButtons) {
            let matched = false;
            slabButtons.forEach(b => {
                if (parseFloat(b.dataset.rate) === rateParam) {
                    slabButtons.forEach(btn => btn.classList.remove('active'));
                    b.classList.add('active');
                    matched = true;
                }
            });
            if (!matched && customRateInput) {
                slabButtons.forEach(btn => btn.classList.remove('active'));
                customRateInput.value = rateParam;
            }
        }
    }
}

// Dynamic Footer Runtime Sync
async function initDynamicFooter() {
    const footer = document.querySelector('footer.site-footer');
    if (!footer) return;

    try {
        let footerData = null;
        try {
            const res = await fetch('http://localhost:8080/api/footer');
            if (res.ok) {
                const json = await res.json();
                if (json.success && json.footer) footerData = json.footer;
            }
        } catch (e) {}

        if (!footerData) {
            const fallback = await fetch('footer-data.json');
            if (fallback.ok) {
                footerData = await fallback.json();
            }
        }

        if (footerData && footerData.about) {
            const container = footer.querySelector('.container');
            if (!container) return;

            const about = footerData.about;
            const col2 = footerData.col2;
            const col3 = footerData.col3;
            const col4 = footerData.col4;
            const bottom = footerData.bottom;

            let col2Html = '';
            if (col2 && col2.links) {
                col2Html = col2.links.map(l => `<li><a href="${l.url}">${l.label}</a></li>`).join('\n                        ');
            }

            let col3Html = '';
            if (col3 && col3.links) {
                col3Html = col3.links.map(l => `<li><a href="${l.url}">${l.label}</a></li>`).join('\n                        ');
            }

            let col4Html = '';
            if (col4 && col4.description) {
                col4Html += `<p style="margin-bottom: 0.75rem; color: #cbd5e1; font-size: 0.875rem;">${col4.description}</p>\n`;
            }
            if (col4 && col4.links) {
                col4Html += col4.links.map(l => {
                    const btnClass = l.type === 'secondary' ? 'btn-secondary' : 'btn-primary';
                    const targetAttr = l.target ? ` target="${l.target}" rel="noopener noreferrer"` : '';
                    return `<a href="${l.url}"${targetAttr} class="${btnClass}" style="width: 100%; justify-content: center; margin-bottom: 0.5rem; text-decoration: none;">${l.label}</a>`;
                }).join('\n                    ');
            }

            let bottomLinksHtml = '';
            if (bottom && bottom.links) {
                bottomLinksHtml = bottom.links.map(l => `<a href="${l.url}">${l.label}</a>`).join(' &bull; ');
            }

            const disclaimerHtml = bottom && bottom.disclaimer ? `
            <div class="footer-disclaimer" style="margin-top: 1.5rem; padding-top: 1rem; border-top: 1px solid #1e293b; font-size: 0.75rem; color: #64748b; line-height: 1.5;">
                <strong>Disclaimer:</strong> ${bottom.disclaimer}
            </div>` : '';

            const safeLogo = about.logo || 'logo-dark.png';
            const safeLogoAlt = (about.logoAlt && about.logoAlt.toLowerCase().includes('gst calculator')) ? about.logoAlt : 'gst calculator';

            container.innerHTML = `
            <div class="footer-grid">
                
                <div class="footer-col">
                    <a href="index.html" style="display: inline-block; margin-bottom: 0.75rem; text-decoration: none;" title="GST Calculator Home">
                        <img src="${safeLogo}" alt="${safeLogoAlt}" class="footer-logo" width="160" height="48" onerror="this.src='logo-dark.png'">
                    </a>
                    <h4>${about.title || 'GST Calculator India'}</h4>
                    <p style="margin-bottom: 1rem; color: #cbd5e1;">
                        ${about.description || ''}
                    </p>
                    <div class="footer-contact-info">
                        <p><strong>Standards:</strong> ${about.standards || ''}</p>
                        <p><strong>Scope:</strong> ${about.scope || ''}</p>
                        <p><strong>Jurisdiction:</strong> ${about.jurisdiction || ''}</p>
                    </div>
                </div>

                <div class="footer-col">
                    <h4>${col2.title || 'Quick Links'}</h4>
                    <ul class="footer-links">
                        ${col2Html}
                    </ul>
                </div>

                <div class="footer-col">
                    <h4>${col3.title || 'Guides & Advice'}</h4>
                    <ul class="footer-links">
                        ${col3Html}
                    </ul>
                </div>

                <div class="footer-col">
                    <h4>${col4.title || 'Government Portals'}</h4>
                    ${col4Html}
                </div>

            </div>

            <div class="footer-bottom">
                <div>${bottom.copyright || ''}</div>
                <div class="footer-bottom-links">
                    ${bottomLinksHtml}
                </div>
            </div>${disclaimerHtml}
            `;
        }
    } catch (err) {
        // Silently preserve pre-rendered HTML
    }
}

// Mobile Navigation Toggle
function initMobileMenu() {
    const navbar = document.querySelector('.navbar');
    const navLinks = document.querySelector('.nav-links');
    if (!navbar || !navLinks) return;

    // Ensure toggle button exists in DOM
    let toggleBtn = document.getElementById('mobileMenuToggle');
    if (!toggleBtn) {
        let navActions = navbar.querySelector('.nav-actions');
        if (!navActions) {
            navActions = document.createElement('div');
            navActions.className = 'nav-actions';
            navbar.appendChild(navActions);
        }
        toggleBtn = document.createElement('button');
        toggleBtn.className = 'mobile-menu-toggle';
        toggleBtn.id = 'mobileMenuToggle';
        toggleBtn.setAttribute('aria-label', 'Toggle Navigation Menu');
        toggleBtn.setAttribute('aria-expanded', 'false');
        toggleBtn.setAttribute('title', 'Menu');
        toggleBtn.innerHTML = '<span class="bar"></span><span class="bar"></span><span class="bar"></span>';
        navActions.appendChild(toggleBtn);
    }

    // Ensure backdrop exists
    let backdrop = document.querySelector('.mobile-nav-backdrop');
    if (!backdrop) {
        backdrop = document.createElement('div');
        backdrop.className = 'mobile-nav-backdrop';
        document.body.appendChild(backdrop);
    }

    function openMenu() {
        toggleBtn.classList.add('active');
        toggleBtn.setAttribute('aria-expanded', 'true');
        navLinks.classList.add('active');
        backdrop.classList.add('active');
        document.body.classList.add('nav-open');
    }

    function closeMenu() {
        toggleBtn.classList.remove('active');
        toggleBtn.setAttribute('aria-expanded', 'false');
        navLinks.classList.remove('active');
        backdrop.classList.remove('active');
        document.body.classList.remove('nav-open');
    }

    if (toggleBtn.dataset.bound !== 'true') {
        toggleBtn.dataset.bound = 'true';
        toggleBtn.addEventListener('click', (e) => {
            e.stopPropagation();
            if (navLinks.classList.contains('active')) {
                closeMenu();
            } else {
                openMenu();
            }
        });

        backdrop.addEventListener('click', closeMenu);

        navLinks.querySelectorAll('a').forEach(link => {
            if (link.classList.contains('dropdown-trigger')) {
                link.addEventListener('click', (e) => {
                    if (window.innerWidth <= 1024) {
                        e.preventDefault();
                        const parent = link.closest('.nav-dropdown');
                        if (parent) parent.classList.toggle('open');
                    }
                });
            } else {
                link.addEventListener('click', closeMenu);
            }
        });

        document.addEventListener('keydown', (e) => {
            if (e.key === 'Escape' && navLinks.classList.contains('active')) {
                closeMenu();
            }
        });

        window.addEventListener('resize', () => {
            if (window.innerWidth > 1024 && navLinks.classList.contains('active')) {
                closeMenu();
            }
        });
    }
}

// Initialize on Load
document.addEventListener('DOMContentLoaded', () => {
    initMobileMenu();
    initFaqAccordion();
    checkUrlParams();
    if (hsnResultsContainer) renderHsnList(HSN_DATABASE);
    recalculate();
    initDynamicFooter();
});

if (document.readyState !== 'loading') {
    initMobileMenu();
    initFaqAccordion();
}
