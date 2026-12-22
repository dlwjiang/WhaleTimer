import { site } from '../site.config.mjs';
export const escape = (value) => String(value).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const email = `<a href="mailto:${escape(site.supportEmail)}">${escape(site.supportEmail)}</a>`;
export const faqs = [
  ['Is the Pomodoro timer free, or do I need a subscription?', 'The timer, all nine languages, Widgets, Live Activities, and Mochi, Pip, and Pebble are free forever. Additional companion packs are optional one-time purchases. There are no subscriptions.'],
  ['Does Tick & Kin punish me or break a streak if I pause or stop early?', 'No. Tick & Kin has no dying virtual trees, no streak counters, and no guilt trips. Pause keeps your remaining time, switching apps never penalizes you, and each next focus or break session waits for you to start it.'],
  ['Can I use the timer in my browser?', 'Yes. The timer on this page is free to use with Mochi. Choose a preset or custom durations, then start focusing. Your session is saved in this browser so you can refresh and continue. Each focus session and break starts when you choose.'],
  ['Can I use it as a Pomodoro timer?', 'Yes. Choose Gentle (15/3), Classic (25/5), Deep (50/10), Quick try (1/1), or customize any focus and break length from 1 minute up. The iPhone and iPad app also lets you enable short and long breaks separately.'],
  ['Does Tick & Kin work offline?', 'The iPhone, iPad, and iPhone Duo app’s timer, illustrated rooms, animal companions, and recorded voice cues work 100% offline—even in Airplane Mode. Buying or restoring optional companion packs requires an internet connection.'],
  ['Do I need an account?', 'No. There is no sign-up, login, or cloud sync. Your settings and current timer stay on your device, and the native app has no ads or analytics. This website uses Vercel Web Analytics to measure visits.'],
  ['Are the companions AI chatbots or needy virtual pets?', 'No. Companions feel like a calm little desk friend—tap one to see a reaction and hear an optional recorded greeting. They do not listen to you, hold AI chats, need feeding, or punish you if you stop studying.'],
  ['Does it support iPad landscape, Widgets, and iPhone Duo?', 'Yes. Turn an iPad or iPhone sideways for a landscape desk flip clock, track active sessions with Home Screen Widgets and Live Activities, or fold iPhone Duo into Tabletop, Book, and Cover screen layouts without resetting your timer.'],
  ['Is Tick & Kin a good homework timer and study buddy for kids?', 'Yes. Parents prop it beside elementary school worksheets in Airplane Mode because it has no ads, accounts, popups, or external links, supports short 5- or 10-minute blocks, and uses soft recorded break cues instead of harsh buzzers.'],
  ['Which languages are supported?', 'English, Japanese, Korean, Simplified Chinese, Traditional Chinese, Spanish, Brazilian Portuguese, French, and German. All language options are included for free. Traditional and Simplified Chinese share Mandarin voice recordings.'],
];
export const faqHTML = (items = faqs) => items.map(([q, a]) => `<details><summary>${escape(q)}<span aria-hidden="true">+</span></summary><p>${escape(a)}</p></details>`).join('');
const guideFaqSection = (items) => `<section id="guide-questions" class="guide-faq"><h2>Common questions</h2><div class="faq-list">${faqHTML(items)}</div></section>`;
const tableHTML = (headers, rows) => `<div class="table-wrap"><table><thead><tr>${headers.map((h) => `<th>${escape(h)}</th>`).join('')}</tr></thead><tbody>${rows.map((row) => `<tr>${row.map((cell, i) => i === 0 ? `<th scope="row">${escape(cell)}</th>` : `<td>${escape(cell)}</td>`).join('')}</tr>`).join('')}</tbody></table></div>`;
const sprite = (name, altText, loading = 'lazy') => `<span class="sprite"><img src="/art/${name}.webp" alt="${escape(altText)}" width="1200" height="400" loading="${loading}"></span>`;
// Existing app artwork, grouped exactly as the StoreKit companion packs.
export const companionPacks = [
  { id: 'midnight-cafe', name: 'Midnight Café', room: 'cafe', ledge: 0.720, companions: [
    { id: 'jun', name: 'Jun', role: 'Barista', seat: 0.6871, center: 0.5373, top: 0.0331 },
    { id: 'bean', name: 'Bean', role: 'Café cat', seat: 0.8737, center: 0.4848, top: 0.0511 },
    { id: 'maple', name: 'Maple', role: 'Red-panda baker', seat: 0.7652, center: 0.4595, top: 0.0152 },
  ] },
  { id: 'moonlight-academy', name: 'Moonlight Academy', room: 'academy', ledge: 0.708, companions: [
    { id: 'luna', name: 'Luna', role: 'Star-atlas scholar', seat: 0.7, center: 0.5134, top: 0.0276 },
    { id: 'atlas', name: 'Atlas', role: 'Library owl', seat: 0.93, center: 0.4793, top: 0.0262 },
    { id: 'wisp', name: 'Wisp', role: 'Moth librarian', seat: 0.7133, center: 0.5215, top: 0.1104, aspect: 0.75 },
  ] },
  { id: 'orbital-night-shift', name: 'Orbital Night Shift', room: 'orbit', ledge: 0.700, companions: [
    { id: 'nova', name: 'Nova', role: 'Orbital study partner', seat: 0.7192, center: 0.5562, top: 0.0249 },
    { id: 'orbit', name: 'Orbit', role: 'Mission robot', seat: 0.7369, center: 0.5028, top: 0.0304 },
    { id: 'comet', name: 'Comet', role: 'Space courier', seat: 0.7342, center: 0.4995, top: 0.0345 },
  ] },
  { id: 'dawn-patrol', name: 'Dawn Patrol', room: 'harbor', ledge: 0.6426, companions: [
    { id: 'maris', name: 'Maris', role: 'Lighthouse keeper', seat: 0.70, center: 0.4872, top: 0.035 },
    { id: 'wick', name: 'Wick', role: 'Puffin navigator', seat: 0.78, center: 0.4878, top: 0.0517 },
    { id: 'cove', name: 'Cove', role: 'Harbor seal', seat: 0.78, center: 0.4961, top: 0.0817 },
  ] },
];
function packCard(companion, pack) {
  // Uniform scaling keeps each seated body on the painted ledge. Wisp has a
  // narrower source cell; using the other sheets' aspect would stretch its wings.
  const aspect = companion.aspect ?? 1.5;
  const height = Math.min(0.62, (pack.ledge / 1.5 - 0.04) / (companion.seat - companion.top));
  const width = height * aspect;
  const left = 0.5 - companion.center * width;
  const top = (pack.ledge / 1.5 - companion.seat * height) * 1.4;
  const style = `--sprite-width:${(width * 100).toFixed(3)}%;--sprite-left:${(left * 100).toFixed(3)}%;--sprite-top:${(top * 100).toFixed(3)}%;--sprite-aspect:${aspect}`;
  return `<article class="companion-card"><div class="companion-art pack-art" style="${style}"><img class="room" src="/art/${pack.room}.webp" alt="${escape(pack.name)} illustrated room backdrop" width="900" height="600" loading="lazy"><span class="sprite"><img src="/art/${companion.id}-sprite.webp" alt="${escape(companion.name)}, ${escape(companion.role.toLowerCase())} companion in ${escape(pack.name)}" width="1000" height="${companion.id === 'wisp' ? '667' : '333'}" loading="lazy"></span></div><div class="companion-info"><h4>${companion.name}</h4><p>${companion.role}</p></div></article>`;
}
const cta = () => site.appStoreUrl ? `<a class="button" href="${escape(site.appStoreUrl)}">Download on the App Store <span aria-hidden="true">↗</span></a>` : '<a class="button" href="#companions">Meet your companions <span aria-hidden="true">↗</span></a>';
const section = (id, title, content) => `<section id="${id}"><h2>${title}</h2>${content}</section>`;

function duoLayoutsGrid() {
  return `<div class="duo-layouts" role="list" aria-label="iPhone Duo layouts">
    <article class="duo-layout-card is-tabletop" role="listitem">
      <div class="duo-stage">
        <img class="duo-hardware-cutout" src="/art/duo-tabletop-cutout.webp" width="860" height="1120" alt="iPhone Duo folded in Tabletop mode: Mochi perched on the windowsill right above the physical hinge with a full-width 20:14 flip clock and Pause controls below." loading="lazy" decoding="async">
      </div>
      <div class="duo-card-meta">
        <span class="duo-tag">Half-folded · 90–135°</span>
        <h3>Tabletop mode</h3>
        <p>Your companion perches right on the ledge above the hinge while the full-width flip clock anchors on the lower half.</p>
      </div>
    </article>
    <article class="duo-layout-card is-book" role="listitem">
      <div class="duo-stage">
        <div class="duo-bezel duo-bezel-book">
          <img src="/art/duo-book-luna.webp" width="1360" height="957" alt="iPhone Duo unfolded in Book mode: Luna in Moonlight Academy on the left page and a floating 25:00 split-flap timer on the right page." loading="lazy" decoding="async">
          <span class="duo-crease" aria-hidden="true"></span>
        </div>
      </div>
      <div class="duo-card-meta">
        <span class="duo-tag">Unfolded · Wide spread</span>
        <h3>Book mode</h3>
        <p>Open flat for two balanced pages: your companion and painted room on the left, the frosted flip clock on the right.</p>
      </div>
    </article>
    <article class="duo-layout-card is-cover" role="listitem">
      <div class="duo-stage">
        <div class="duo-bezel duo-bezel-cover">
          <img src="/art/duo-cover-pip.webp" width="760" height="1106" alt="iPhone Duo folded closed on the cover screen: Pip reading in the sunlit botanical study above a compact 25:00 flip clock." loading="lazy" decoding="async">
        </div>
      </div>
      <div class="duo-card-meta">
        <span class="duo-tag">Folded · Cover screen</span>
        <h3>Pocket view</h3>
        <p>Close your iPhone Duo and keep going one-handed—with your companion tucked above a compact flip clock.</p>
      </div>
    </article>
  </div>`;
}

export function home() {
  return `<section class="hero wrap" aria-labelledby="hero-heading">
    <div class="hero-copy">
      <h1 id="hero-heading">Set it down.<br>Start the <em>clock.</em></h1>
      <p class="hero-lede">A cute Pomodoro timer for iPhone, iPad, and iPhone Duo, with illustrated companions to keep you company while you study, read, or work.</p>
      <div class="hero-actions">${cta()}<a class="text-link" href="#timer">Try the timer <span aria-hidden="true">↓</span></a></div>
      ${site.appStoreUrl ? '' : '<p class="availability">Coming soon to the App Store.</p>'}
    </div>
    <figure class="hero-duo-visual">
      <img src="/art/duo-desk-morning.webp" width="1440" height="960" alt="iPhone Duo half-folded in Tabletop mode on a sunlit wooden desk beside a cup of matcha and a notebook, showing Mochi perched above the hinge and a 25:00 split-flap focus timer below." fetchpriority="high" decoding="async">
      <figcaption>iPhone Duo · Tabletop mode — companion perched above the hinge, split-flap clock below.</figcaption>
    </figure>
  </section>
  <section id="iphone-duo" class="duo-showcase section-space" aria-labelledby="duo-heading">
    <div class="wrap">
      <div class="duo-header">
        <div>
          <p class="eyebrow">Built for iPhone Duo</p>
          <h2 id="duo-heading">Three postures.<br><em>One calm timer.</em></h2>
        </div>
        <div class="duo-header-side">
          <p>Tick &amp; Kin adapts fluidly as you fold—from Tabletop to Book mode to the cover screen. Folding changes the layout, never the timer.</p>
          <a class="text-link" href="/ipad-flip-clock/">iPhone Duo &amp; iPad guide <span aria-hidden="true">↗</span></a>
        </div>
      </div>
      ${duoLayoutsGrid()}
    </div>
  </section>
  <section id="timer" class="web-timer-section wrap section-space" aria-labelledby="timer-heading">
    <div class="web-timer-copy">
      <p class="eyebrow">Try it in your browser</p>
      <h2 id="timer-heading">Focus with <em>Mochi.</em></h2>
      <p class="web-timer-lede">Test the split-flap Pomodoro timer right here—no sign-up needed. Choose a preset or set custom durations; your session stays saved in this browser.</p>
      <p class="web-timer-note">Companion selection, gentle voice cues in 9 languages, Widgets, Live Activities, and iPhone Duo modes live in the free iPhone and iPad app.</p>
    </div>
    <div class="hero-figure" data-web-timer aria-label="Pomodoro timer with Mochi">
    <div class="hero-scene"><div class="timer-art">
      <img class="room" src="/art/window.webp" width="1400" height="933" alt="Sunlit windowsill room backdrop" loading="lazy">
      ${sprite('mochi', 'Mochi, a scarf-wearing cat companion on a sunny windowsill')}
      </div><div class="preview-clock"><div class="clock-label"><span data-timer-phase>Focus</span><span data-timer-status>Ready</span></div>
        <div id="timer-display" data-timer-display role="timer" aria-label="Time remaining" aria-live="off"><span class="sr-only">25:00</span><div class="digits" aria-hidden="true"><span>2</span><span>5</span><b>:</b><span>0</span><span>0</span></div></div>
        <div class="timer-actions"><button type="button" data-timer-toggle disabled>Start focusing</button><button type="button" data-timer-reset disabled>Reset</button></div>
      </div>
    </div><p class="sr-only" role="status" data-timer-announcement></p>
    <details class="timer-settings" data-timer-settings hidden><summary>Timer settings</summary>
      <form><fieldset><legend class="sr-only">Focus and break durations</legend>
        <label class="timer-preset">Preset<select name="preset"><option value="gentle">Gentle · 15 / 3</option><option value="classic" selected>Classic · 25 / 5</option><option value="deep">Deep · 50 / 10</option><option value="quick">Quick try · 1 / 1</option><option value="custom">Custom</option></select></label>
        <label>Focus (minutes)<input name="focus" type="number" min="1" max="120" step="1" value="25" required></label>
        <label>Break (minutes)<input name="break" type="number" min="1" max="60" step="1" value="5" required></label>
        <button class="button" type="submit">Set timer</button>
      </fieldset><p class="timer-settings-hint">Reset an active timer to change its durations.</p><p role="alert" data-timer-error></p></form>
    </details>
    <noscript><p class="timer-noscript">Enable JavaScript to use the timer.</p></noscript></div>
  </section>
  <section id="how-it-works" class="ritual wrap section-space"><div class="section-intro"><h2>Focus, then<br><em>take a break.</em></h2></div>
    <ol class="steps"><li><span class="step-number">01</span><div><h3>Set your timer</h3><p>Choose 15, 25, or 50 minutes of focus, or set your own duration and break length.</p></div></li><li><span class="step-number">02</span><div><h3>Choose a companion</h3><p>In the app, choose a companion and tap to say hello. Voice cues and sound effects are optional.</p></div></li><li><span class="step-number">03</span><div><h3>Take a break</h3><p>Pause whenever you need to. The next session waits for you to start it.</p></div></li></ol>
  </section>
  <section id="companions" class="companions section-space"><div class="wrap"><div class="section-heading"><h2>Meet your <em>companions.</em></h2><p>All three free in the app.</p></div>
    <div class="companion-grid">${[
      ['mochi', 'window', 'Mochi', 'A cat by the window', 'Sunlit windowsill study room'],
      ['pip', 'study', 'Pip', 'A botanist in the study', 'Warm botanical study room'],
      ['pebble', 'river', 'Pebble', 'An otter by the river', 'Quiet riverside study scene'],
    ].map(([id, room, name, role, roomAlt]) => `<article class="companion-card"><div class="companion-art ${id}"><img class="room" src="/art/${room}.webp" alt="${escape(roomAlt)}" width="900" height="600" loading="lazy">${sprite(id, `${name}, ${role.toLowerCase()}`)}</div><div class="companion-info"><h3>${name}</h3><p>${role}</p></div></article>`).join('')}</div>
    <div class="pack-collection"><div class="section-heading"><h2>Companion packs</h2><p>Choose one pack or get all 12 companions with the Four-Pack Collection. Pay once.</p></div>
      ${companionPacks.map((pack) => `<section class="companion-pack" aria-labelledby="${pack.id}"><h3 id="${pack.id}">${pack.name}</h3><div class="companion-grid">${pack.companions.map((companion) => packCard(companion, pack)).join('')}</div></section>`).join('')}
    </div>
  </div></section>
  <section class="details-section wrap section-space" aria-label="Who Tick and Kin is built for"><div class="detail-grid"><article><h3>iPhone Duo &amp; iPad desk clock</h3><p>Fold iPhone Duo into a tabletop desk clock with your companion above the hinge, open flat into Book mode, or prop an iPad sideways beside your notebook.</p><div class="detail-links"><a class="text-link" href="/ipad-flip-clock/">iPhone Duo &amp; iPad guide ↗</a></div></article><article><h3>Cozy alternative to Forest</h3><p>Want a cute study timer without subscriptions, accounts, or dying trees when you stop? The core timer and three companions are free forever, with optional one-time packs.</p><div class="detail-links"><a class="text-link" href="/forest-alternative/">No-subscription guide ↗</a></div></article><article><h3>A little desk friend, zero guilt</h3><p>Offline animal and illustrated companions sit beside a quiet split-flap clock with gentle voice cues in 9 languages—no feeding chores, streak guilt, or AI chat.</p><div class="detail-links"><a class="text-link" href="/visual-focus-timer/">Offline desk buddy guide ↗</a></div></article><article><h3>Elementary homework &amp; kids</h3><p>Works 100% offline in Airplane Mode with short 5-, 10-, or 15-minute blocks, friendly study buddies, and zero ads, accounts, or popups beside a worksheet.</p><div class="detail-links"><a class="text-link" href="/kids-homework-timer/">Kids &amp; homework guide ↗</a><a class="text-link" href="/privacy/">Privacy policy ↗</a></div></article></div></section>
  <section id="questions" class="faq-section wrap section-space"><div class="section-intro"><h2>Questions</h2><p><a class="text-link" href="/support/">Contact support ↗</a></p></div><div class="faq-list">${faqHTML()}</div></section>`;
}

export function privacy() {
  return `<div class="summary-box"><h2>How your data is handled</h2><ul><li>Your timer and settings are stored locally.</li><li>We do not receive your focus sessions or sell your personal information.</li><li>Apple processes optional in-app purchases.</li><li>This website uses Vercel Web Analytics to measure visits.</li><li>If you email us, we receive what you choose to send.</li></ul></div>
  ${section('scope', '1. Who this policy covers', `<p>This policy describes the Tick & Kin iPhone and iPad app and this marketing website, operated by ${escape(site.publisher)} (“we”, “us”). For privacy questions, contact ${email}.</p>`)}
  ${section('app-data', '2. Information in the app', '<p>The app stores preferences, your selected companion, and your current timer/session state on your device using local app storage. It uses this information to remember your choices and resume your timer. We do not operate an account or cloud-sync service, and this information is not sent to our servers.</p><p>The app does not include advertising, tracking, or third-party analytics SDKs. It does not request access to your contacts, location, camera, or microphone. Prepared voice recordings play on your device; the app does not record your speech or provide an online AI chat service.</p>')}
  ${section('apple', '3. Apple purchases and device services', '<p>Optional companion purchases and purchase restoration are handled by Apple through the App Store. The app checks Apple-provided purchase entitlements to unlock your companions. We do not receive your payment card details. Apple handles purchase information under its own <a href="https://www.apple.com/legal/privacy/">privacy policy</a>.</p><p>If you enable session reminders, the app asks for notification permission and schedules local notifications. You can change permission in your device’s Settings. Device backups and any diagnostic information you choose to share with Apple are controlled by your Apple and device settings.</p>')}
  ${section('website', '4. Visiting this website', '<p>This website uses Vercel Web Analytics to understand traffic, including pages visited, referrers, approximate location, and browser and device information. Vercel processes these visits into aggregate statistics without third-party cookies or identifiers that track visitors across websites. We do not send timer settings or session data as analytics events. See <a href="https://vercel.com/docs/analytics/privacy-policy">Vercel’s analytics privacy information</a>.</p><p>The website does not require an account. Fonts and artwork are served with the website rather than from third-party font or image services.</p><p>If you use the web timer, its durations and current session are saved in your browser’s local storage so they can resume after a refresh. This information is not sent to us or synced with the iPhone or iPad app. Clear this site’s data in your browser to remove it. The timer still works if local storage is unavailable, but cannot remember the session after a refresh.</p><p>When you visit, the hosting service necessarily receives connection information such as your IP address, requested URL, browser information, and request time to deliver and protect the site. Its operational logs may retain this information. This differs from data generated inside the app, which we do not receive.</p><p>Links to Apple and other external sites are governed by those sites’ own policies.</p>')}
  ${section('support', '5. Contacting support', '<p>If you contact us, we receive your email address, message, and any attachments or technical details you send. We use them to respond, troubleshoot, and handle your request. Please do not send passwords, payment card details, or information you do not want to share.</p><p>Support correspondence is processed through our email provider and retained only as long as needed to address the request and meet applicable recordkeeping requirements. Hosting and email providers may process information in countries other than your own.</p>')}
  ${section('choices', '6. Retention, deletion, and your choices', `<p>Local app data remains on your device until it is changed or removed. Deleting the app using iOS or iPadOS removes its local app container; offloading the app can preserve its data. Backups may retain earlier copies according to your device settings. Removing the app does not cancel or erase Apple’s purchase records.</p><p>There is no Tick & Kin account to delete. For access, correction, or deletion requests concerning support correspondence, email ${email}. Depending on your location, you may have additional rights to restrict or object to processing, receive a copy of your data, or complain to a local data protection authority. We respond as required by applicable law.</p><p>Where applicable, we process support and operational information to respond to requests, keep the website working securely, and meet legal obligations. We do not sell personal information or share it for cross-context behavioral advertising.</p>`)}
  ${section('children', '7. Children and privacy', `<p>The app does not ask users to submit personal information. If you believe a child has provided personal information to us through support, contact ${email} so we can address it, including deleting it where appropriate.</p>`)}
  ${section('changes', '8. Changes to this policy', '<p>If our data practices change, we will update this page and its effective date. Material changes will be communicated as required by applicable law. The practices described here apply to the current app and website.</p>')}`;
}

export function terms() {
  return `  ${section('provider', '1. Provider and scope', `<p>Tick & Kin and this website are provided by ${escape(site.publisher)}. Contact ${email} with questions about these terms.</p><p>These terms describe the website and our product-specific practices. The app’s license is governed by <a href="https://www.apple.com/legal/internet-services/itunes/dev/stdeula/">Apple’s Standard Licensed Application End User License Agreement (Standard EULA)</a>, unless a separate custom license is displayed for the app in the App Store. These terms do not replace that license or override rights you have under applicable consumer law.</p>`)}
  ${section('purpose', '2. Using Tick & Kin', '<p>Tick & Kin is a personal focus and break timer with illustrated companions. You choose your session lengths and when to start, pause, or reset. It is a general productivity tool, not medical advice, treatment, or a safety-critical alarm.</p><p>Use the app and website lawfully, respect others’ rights, and do not interfere with their operation or security. Your use of the app is also subject to the usage rights and restrictions in its applicable license.</p>')}
  ${section('purchases', '3. Optional purchases', '<p>The timer, supported languages, and the Mochi, Pip, and Pebble companions are included free. Additional companion packs are optional one-time in-app purchases, not recurring subscriptions. Prices, currencies, taxes, and availability are shown by Apple before you confirm a purchase.</p><p>The Four-Pack Collection includes Midnight Café, Moonlight Academy, Orbital Night Shift, and Dawn Patrol. Existing collection owners get Dawn Patrol when they update the app. It does not promise access to future packs. Purchases can be restored with the same Apple Account through the app’s Restore Purchases option, subject to Apple’s purchase records and policies.</p><p>Apple processes payments and handles eligible refund requests. You can request assistance through <a href="https://reportaproblem.apple.com/">Apple’s purchase support</a>. Any statutory refund or consumer rights remain unaffected.</p>')}
  ${section('availability', '4. Availability and reminders', `<p>We aim to keep the app useful and the website accurate, but features may change with updates, device capabilities, or operating-system changes. Notifications may be delayed or silenced by device settings, Focus modes, or the operating system. Do not rely on Tick & Kin for critical reminders.</p><p>${site.appStoreUrl ? `App Store availability depends on device and region; see the <a href="${escape(site.appStoreUrl)}">App Store listing</a> for current compatibility.` : 'App Store availability depends on device, region, and release status. The website will link to the App Store when a listing is available.'} The free browser timer runs independently of the app; it does not sync sessions or purchases. App layouts may vary by device.</p>`)}
  ${section('ownership', '5. Artwork and intellectual property', '<p>The app, website, branding, and illustrations are protected by applicable intellectual-property laws. Using them does not transfer ownership or grant a right to redistribute or sell the artwork. Separately licensed components remain subject to their respective licenses.</p>')}
  ${section('privacy', '6. Privacy', '<p>Our <a href="/privacy/">Privacy Policy</a> explains local app storage, Apple purchases, website analytics and delivery, and information you provide when contacting support.</p>')}
  ${section('rights', '7. Your rights', '<p>The applicable app license governs warranties, liability, and termination for the app. Nothing on this page limits rights or remedies that cannot be excluded under the laws that apply to you. We do not promise a particular productivity result from using the app.</p>')}
  ${section('updates', '8. Updates and contact', `<p>We may update these terms to reflect product or legal changes. The date above identifies the current version. For questions or a copy of a previous version, contact ${email}.</p>`)}`;
}

export function support() {
  return `<div class="contact-box"><h2>Email us</h2><p>${email}</p><p>Include your device model, iOS or iPadOS version, app version, and a short description of what happened. If you attach a screenshot, remove any personal information.</p></div>
  ${section('web-timer', 'Using the web timer', '<p>Use the <a href="/#timer">timer on the homepage</a> to focus with Mochi. Open Timer settings to choose a preset or set focus and break durations, then select Set timer. Pause keeps your remaining time; Reset returns to a fresh focus session and lets you change durations.</p><p>When a session ends, start the next focus session or break when you are ready. The web timer is silent and does not send notifications. If your browser suspends the page, the countdown catches up when you return, without starting another session.</p><p>Your durations and session are saved locally in this browser. Refreshing resumes the same timer when browser storage is available. To remove saved data, clear this site’s data in your browser. The browser timer does not sync with the iPhone or iPad app.</p>')}
  ${section('getting-started', 'Getting started', '<p>Choose a companion, select a timer preset in Settings, and start focusing. Gentle uses 15 minutes of focus and a 3-minute break, Classic uses 25 / 5, and Deep uses 50 / 10. The one-minute Quick try preset lets you try a full cycle.</p><p>Each next session starts explicitly. Short breaks and long breaks can be enabled separately. Long breaks replace every fourth short break when enabled.</p>')}
  ${section('restore', 'Restore companion purchases', '<p>Make sure you are signed into the Apple Account used for the purchase, connect to the internet, then open Settings → Companion packs → Restore Purchases. If a purchase is pending approval, it may not unlock immediately. If the pack is still missing, email us with the pack name and the steps you tried. Do not send payment card details.</p>')}
  ${section('sound', 'Check sound and reminders', '<p>Voice cues and sound effects are optional and have separate settings. Check those settings and your device volume if a companion is quiet. For reminders, check notification permission in your device’s Settings. Focus modes and system settings can silence notifications.</p>')}
  ${section('timer', 'Pause or start over', '<p>Use Pause to keep your remaining time. Use the slide-to-reset control to start the timer over. When you return to the app after a session has ended, the next session waits for you to start it.</p>')}
  ${section('data', 'Manage your local data', '<p>There is no account to delete. Settings and current session data are stored on your device. Deleting the app removes its local app container; offloading can preserve it. Backups and Apple purchase records are managed separately. See the <a href="/privacy/#choices">privacy choices section</a> for details.</p>')}
  ${section('billing', 'Billing and refunds', '<p>Apple processes companion purchases. For purchase history or an eligible refund request, visit <a href="https://reportaproblem.apple.com/">reportaproblem.apple.com</a>. We can help troubleshoot access to a companion pack, but cannot directly issue App Store refunds.</p>')}
  ${section('accessibility', 'Accessibility and feedback', `<p>The app supports system text sizing and Reduce Motion. If text, controls, speech, or artwork makes something difficult to use, let us know at ${email}. Tell us the device and setting involved so we can investigate.</p>`)}`;
}

const ipadDuoFaqs = [
  ['What makes Tick & Kin a great tabletop app for iPhone Duo?', 'When you half-fold iPhone Duo (around 90–135°), Tick & Kin aligns the bottom of each painted room’s windowsill or ledge directly to the physical hinge so your companion sits above the fold while the full-width split-flap timer and controls stay anchored below.'],
  ['Does folding or unfolding iPhone Duo reset my Pomodoro timer?', 'No. Folding changes the layout, never the timer. You can start a session on the cover screen, half-fold into Tabletop mode on your desk, or open flat into Book mode without losing a second.'],
  ['Can I use Tick & Kin as an offline iPad landscape flip clock too?', 'Yes. On iPad, landscape mode places your companion and painted room beside the large split-flap clock, keeps the screen awake while timing by default, and works completely offline without an account or subscription.'],
];

export function ipadFlipClock() {
  return `<p class="document-lede">Turn a folded iPhone Duo or an iPad on a stand into a calm split-flap desk clock that stays awake beside your notebook, textbook, or laptop—offline, with no subscription.</p>
  <img class="guide-hero-img" src="/art/duo-tabletop.webp" width="1600" height="800" alt="Tick &amp; Kin in iPhone Duo Tabletop mode, showing an illustrated companion perched above the fold with the split-flap focus timer below." loading="eager">
  <div class="summary-box"><h2>Desk setup at a glance</h2><ul><li>Native iPhone Duo Tabletop mode (companion perched directly above the hinge, full-width flip clock below), Book mode (two balanced pages), and Cover screen view.</li><li>Landscape flip clock built for iPad stands and side-by-side study desks.</li><li>Folding, unfolding, or rotating changes the layout—never an active timer.</li><li>Keep-awake while timing is on by default so your screen stays visible throughout a session.</li><li>Home Screen Widgets, Live Activities, and three free companions (Mochi, Pip, Pebble) with zero ads or subscriptions.</li></ul></div>
  ${section('duo-modes', 'iPhone Duo: Tabletop, Book, and Pocket layouts', `<p>On iPhone Duo (iOS 27.1 and newer), Tick &amp; Kin responds natively to the hinge so it works as a dedicated tabletop desk companion rather than a stretched phone app. Half-fold into Tabletop mode and your companion sits right on the upper ledge above the crease, with paws and boots hanging gently over the edge while the flip clock and controls stay anchored on the lower half.</p><p>Open flat into Book mode and the app splits into two balanced pages: your companion and illustrated room on the left, the frosted split-flap clock on the right. Close the phone to keep going one-handed on the cover screen.</p>${duoLayoutsGrid()}${tableHTML(['Posture / Device', 'Layout', 'Best for'], [
    ['iPhone Duo · Tabletop (90–135°)', 'Companion perched above the hinge; full-width flip clock below', 'Sitting beside a laptop or textbook with no stand required'],
    ['iPhone Duo · Book mode (open)', 'Illustrated room & companion on the left page; flip clock on the right', 'Wide desk view and browsing rooms at a glance'],
    ['iPhone Duo · Cover screen (closed)', 'Companion tucked above a compact split-flap clock', 'Quick one-handed starts, pauses, and timers on the go'],
    ['iPad · Landscape & Portrait', 'Side-by-side desk flip clock or stacked vertical view', 'Dedicated study clock on an iPad stand or homework desk'],
  ])}`)}
  ${section('ipad-landscape', 'Setting up an iPad desk flip clock', '<p>Prop your iPad horizontally on a stand next to your laptop or open textbook. In landscape, Tick &amp; Kin pairs your chosen companion and painted room beside the split-flap countdown so the remaining time stays legible from across the desk without cluttering your workspace.</p><p>Tap the countdown board at any time to open Settings. Choose Gentle (15/3), Classic (25/5), Deep (50/10), Quick try (1/1), or enter any custom focus and break length from 1 minute up.</p>')}
  ${section('widgets-live', 'Widgets, Live Activities, and offline focus', '<p>When you switch over to GoodNotes, a PDF, or your browser, Lock Screen Live Activities and Home Screen Widgets keep the same timestamp-based countdown in view. Because the artwork, voice cues, and flip clock all live inside the app, you can turn on Airplane Mode or Focus Mode and keep studying with zero popups.</p>')}
  ${guideFaqSection(ipadDuoFaqs)}
  <div class="guide-cta-row">${cta()}<a class="text-link" href="/forest-alternative/">No-subscription comparison ↗</a><a class="text-link" href="/#timer">Try the free web timer ↗</a></div>`;
}

const forestAltFaqs = [
  ['What is a cozy alternative to Forest with no subscription?', 'Tick & Kin is an offline Pomodoro flip-clock timer for iPhone, iPad, and iPhone Duo. The core timer, custom durations, Widgets, Live Activities, all nine languages, and three companions (Mochi the cat, Pip the botanist, and Pebble the river otter) are free forever, with optional one-time companion packs and zero subscriptions.'],
  ['Does Tick & Kin kill a pet or punish me if I stop early or switch apps?', 'No. There are no dying virtual trees, no hungry pets, and no broken streak counters. Pause preserves your remaining time, switching apps to answer a message or check notes never penalizes you, and each next session waits until you tap Start.'],
  ['Is it like a Tamagotchi that sits on my desk while I study?', 'Yes—without the chores or guilt. Your illustrated companion sits in a painted room beside a tactile split-flap clock, reacts with a gentle greeting when tapped, and celebrates softly at break time, all offline with no account required.'],
  ['How do optional companion packs work?', 'Three companions (Mochi, Pip, and Pebble) are free forever. Four themed packs—Midnight Café, Moonlight Academy, Orbital Night Shift, and Dawn Patrol (12 more companions)—are optional one-time App Store purchases, individually or together in the Four-Pack Collection. Never a recurring fee.'],
];

export function forestAlternative() {
  return `<p class="document-lede">A calm desk-companion Pomodoro timer for people who want something like a little friend beside their notebook—without monthly subscriptions, account sign-ups, or dying-tree guilt when you stop.</p>
  <div class="summary-box"><h2>Why people switch to Tick &amp; Kin</h2><ul><li>Free core timer forever: split-flap clock, custom durations, Widgets, Live Activities, 9 languages, and 3 companions (Mochi, Pip, Pebble).</li><li>Zero subscriptions: optional themed room packs are one-time Apple purchases.</li><li>Zero guilt: no dying trees, no broken streaks, no app-locking penalties if you pause or stop early.</li><li>Zero accounts: works 100% offline in Airplane Mode with no login wall, ads, or third-party trackers.</li><li>Native iPhone, iPad landscape, and iPhone Duo Tabletop &amp; Book modes.</li></ul></div>
  ${section('calm-comparison', 'How Tick & Kin compares to guilt-based or subscription timers', `<p>Many popular focus apps lean on streaks, virtual plants that wither if you leave the screen, or recurring monthly subscriptions. That works for some people, but for many students and readers it turns starting a 15-minute study block into another source of anxiety.</p><p>Tick &amp; Kin takes the opposite approach: give you a warm illustrated desk companion and a clear matte flip clock, let you pause or stop whenever life interrupts, and never charge a recurring fee for a timer that runs locally on your own device.</p>${tableHTML(['What matters', 'Tick & Kin', 'Tree / streak timers (e.g., Forest)', 'Subscription Pomodoro apps'], [
    ['Pricing model', 'Free core timer + 3 companions forever; optional one-time packs (no subscription)', 'Paid app with subscription tier for extra features', 'Monthly or annual recurring subscription'],
    ['If you pause or stop early', 'Zero guilt—pause keeps your time; nothing dies or resets a streak', 'Virtual tree withers if you leave or cancel a session', 'Streaks break or session goals show missed days'],
    ['Account & offline use', 'No account; works 100% offline (including Airplane Mode)', 'Account used for sync and social features', 'Often requires sign-up or cloud account'],
    ['Companion feel', '15 illustrated animal & cozy study companions in 7 painted rooms (3 free)', 'Grid of planted trees', 'Plain countdown list or charts'],
    ['Desk & foldable layouts', 'iPhone, iPad landscape, iPhone Duo Tabletop & Book modes, Widgets & Live Activities', 'Standard phone/tablet layout', 'Varies; widgets often behind subscription'],
  ])}`)}
  ${section('desk-friend', 'Like a calm Tamagotchi on your desk—without the chores', '<p>If you have ever wished for something like a tiny Tamagotchi that sits quietly on your desk while you study, doesn’t require an account, and doesn’t make you feel guilty if you stop, that is the exact feeling Tick &amp; Kin is designed around.</p><p>Mochi the cat dozes by a sunlit window, Pebble the otter reads by the river, and optional packs add twelve more companions—from Bean the café cat and Maple the red-panda baker to Atlas the owl and Cove the harbor seal. They keep you company while time passes, celebrate softly when a block ends, and never nag you when you close the app.</p>')}
  ${section('pricing-honesty', 'Pay once if you want more rooms—or use it free forever', '<p>Every core feature works out of the box for free: Gentle (15/3), Classic (25/5), Deep (50/10), Quick try (1/1), custom durations from 1 to 120 minutes, Home Screen Widgets, Live Activities, all nine languages with recorded voice cues, and Mochi, Pip, and Pebble. If you want extra worlds, Midnight Café, Moonlight Academy, Orbital Night Shift, and Dawn Patrol are optional one-time purchases—never a subscription.</p>')}
  ${guideFaqSection(forestAltFaqs)}
  <div class="guide-cta-row">${cta()}<a class="text-link" href="/ipad-flip-clock/">See iPhone Duo &amp; iPad setups ↗</a><a class="text-link" href="/#timer">Try Mochi in your browser ↗</a></div>`;
}

const visualTimerFaqs = [
  ['Is there a study app that feels like having a little friend without AI chat or guilt?', 'Yes. Tick & Kin puts an illustrated companion beside a calm split-flap timer on your desk. Tap your companion for a cute reaction and optional recorded greeting—no AI chatbot conversations, no feeding chores, no dying pets, and no streak guilt if you pause or stop.'],
  ['Which animal companions are included offline?', 'Mochi (a scarf-wearing cat) and Pebble (a river otter) are included free alongside Pip (a botanist). Optional one-time packs add more animal and cozy companions including Bean (café cat), Maple (red-panda baker), Atlas (library owl), Wisp (moth librarian), Comet (space courier), Wick (puffin navigator), and Cove (harbor seal).'],
  ['Does the focus timer work completely offline without an account?', 'Yes. All illustrated rooms, companions, flip-clock sounds, and recorded voice cues in nine languages are stored inside the iPhone and iPad app, so it runs in Airplane Mode with no sign-up or internet connection.'],
];

export function visualFocusTimer() {
  return `<p class="document-lede">An offline focus timer with illustrated animal companions, large split-flap digits, and gentle voice cues—for anyone who wants a study app that feels like having a little friend on their desk without accounts, harsh alarms, or guilt.</p>
  <div class="summary-box"><h2>Why it feels like a calm little desk friend</h2><ul><li>High-contrast split-flap digits make passing time visible at a glance without noisy charts or streaks.</li><li>Offline animal and illustrated companions (Mochi the cat, Pebble the otter, Pip, plus 12 more in optional packs) sit quietly beside your work.</li><li>Zero guilt: nothing dies if you pause or stop early, and the next session waits until you tap Start.</li><li>Optional recorded voice cues in 9 languages and a soft two-strike chime replace jarring phone buzzers.</li><li>Works 100% offline with no account, no ads, no AI chatbot chatter, and full Reduce Motion support.</li></ul></div>
  ${section('little-friend', 'A study companion on your desk—never needy, never noisy', '<p>Virtual pets and gamified timers often ask too much back: feed them every day, protect a 30-day streak, or watch something wither if you have to stop halfway through a chapter. Tick &amp; Kin keeps the warmth of having a tiny companion beside your notebook while removing every source of pressure.</p><p>Pick Mochi the cat by a sunlit window, Pebble the river otter, or another companion from the illustrated rooms. Tap them to say hello and hear an optional recorded greeting, then let them sit quietly while the matte flip clock counts down in your peripheral vision.</p>')}
  ${section('time-blindness', 'Seeing time without watching a stressful screen', '<p>Standard phone alarms hide the clock behind notifications until a siren goes off. Tick &amp; Kin keeps steady, legible flip-clock digits on your desk—or in your Lock Screen Live Activity and Home Screen Widget—so you can feel how much of a 15-, 25-, or 50-minute block remains without picking up your phone and falling into another app.</p><p>Gentle (15/3) and Quick try (1/1) presets make starting a hard task lower-friction, and active sessions survive pausing, locking the screen, or switching apps thanks to timestamp-based timekeeping.</p>')}
  ${section('gentle-audio', 'Gentle transitions in nine languages, 100% offline', '<p>Voice cues and sound effects have separate toggles so you can run completely silent in a library, keep only soft flip clicks and the two-strike chime, or hear a warm recorded break cue from your companion. Everything is stored on your device—no cloud account, no AI chat, and no subscription.</p><p>Tick &amp; Kin is a straightforward personal productivity timer (not medical advice or treatment) built to make starting and stopping work feel lighter.</p>')}
  ${guideFaqSection(visualTimerFaqs)}
  <div class="guide-cta-row">${cta()}<a class="text-link" href="/forest-alternative/">Why no subscriptions or streaks ↗</a><a class="text-link" href="/#timer">Try the free web timer ↗</a></div>`;
}

const kidsHomeworkFaqs = [
  ['What is a good Pomodoro timer for elementary school homework?', 'For elementary school kids, shorter visible blocks work much better than a full 25-minute adult Pomodoro. Tick & Kin lets parents set 5-, 10-, or 15-minute focus blocks with 2- to 5-minute breaks beside a friendly animal companion, completely offline in Airplane Mode.'],
  ['Are the virtual study buddies safe and offline for kids?', 'Yes. Tick & Kin has no ads, no accounts, no third-party analytics, no outbound links, and no AI chatbot listening or messaging. All artwork and recorded voice cues live locally on the iPad or iPhone.'],
  ['Which virtual study buddies are free for kids?', 'Mochi the cat, Pip the botanist, and Pebble the river otter are free forever, along with the full flip-clock timer and all nine languages. Optional companion packs (including more animals like Bean the cat, Maple the red panda, Atlas the owl, Wick the puffin, and Cove the seal) are one-time Apple purchases with no subscription.'],
  ['What happens if my child pauses or stops the timer early?', 'Nothing is punished and no virtual pet or tree dies. Pause holds the remaining time if your child needs to ask a question or sharpen a pencil, and when a block ends, the next session waits until they tap Start again.'],
];

export function kidsHomeworkTimer() {
  return `<p class="document-lede">An offline Pomodoro timer and virtual study buddy for elementary school homework—built to sit beside a worksheet on an iPad or iPhone with zero ads, accounts, popups, or internet distractions.</p>
  <div class="summary-box"><h2>Built to be safe next to a worksheet</h2><ul><li>Works 100% offline, including in Airplane Mode, so kids stay off the internet during homework and reading time.</li><li>No ads, no third-party analytics SDKs, no account creation, no external links, and no AI chatbot listening or messaging.</li><li>Three virtual study buddies—Mochi the cat, Pip the botanist, and Pebble the river otter—are free forever.</li><li>Custom blocks down to 1 minute make 5-minute tidy-ups, 10-minute reading blocks, and 15/3 Gentle homework sessions effortless.</li><li>Gentle recorded voice cues signal break time softly instead of a loud kitchen buzzer, with optional one-time companion packs and no subscription.</li></ul></div>
  ${section('homework-blocks', 'Elementary school Pomodoro recipes that actually fit kids’ attention', `<p>Classic 25-minute Pomodoros are often too long for 6-to-11-year-olds. Letting a visible flip clock and a friendly character hold the boundary takes parents out of the nagging role—<em>“Let’s read until Mochi says break time”</em> feels much lighter than <em>“finish the whole worksheet.”</em></p>${tableHTML(['Homework task', 'Suggested block', 'Why it works'], [
    ['Tidy desk / spelling review', '5 min focus · 2 min break', 'Fast win that lowers resistance to getting started'],
    ['Independent reading or math facts', '10 min focus · 3 min break', 'Clear visual finish line for younger elementary readers'],
    ['Worksheet or writing practice', '15 min focus · 3 min break (Gentle preset)', 'Built-in one-tap preset for steady after-school rhythm'],
    ['Music practice or upper-elementary project', '20–25 min focus · 5 min break', 'Full Classic Pomodoro pace with explicit break starts'],
  ])}`)}
  ${section('virtual-buddies', 'Virtual study buddies kids enjoy—without games or guilt', '<p>Kids love picking who keeps them company—Mochi the cat by the window, Pip reading in the study, or Pebble the otter by the river—and tapping them for a cheerful reaction before starting. Unlike gamified pet apps, there are no mini-games pulling attention away from the worksheet, and no dying-tree penalties if a child pauses to ask for help.</p><p>When the countdown finishes, the companion celebrates with a happy pose and an optional gentle voice cue. Because the next session never auto-starts, kids get a real breather before tapping Start again.</p>')}
  ${section('privacy-promise', 'Strict local privacy for families', '<p>Tick &amp; Kin stores only your timer settings and chosen companion locally on the device. The native app never asks for an email address, microphone access, camera access, location, or contacts. Read the full <a href="/privacy/">Privacy Policy</a> for details on local storage and Apple purchases.</p>')}
  ${guideFaqSection(kidsHomeworkFaqs)}
  <div class="guide-cta-row">${cta()}<a class="text-link" href="/ipad-flip-clock/">iPad desk setup guide ↗</a><a class="text-link" href="/#timer">Try Mochi in your browser ↗</a></div>`;
}

export const pages = [
  { path: '/', file: 'index.html', title: 'Tick & Kin — Cute Pomodoro Timer for iPhone, iPad & iPhone Duo', description: site.description, body: home, kind: 'home' },
  { path: '/ipad-flip-clock/', file: 'ipad-flip-clock/index.html', title: 'iPhone Duo Tabletop Timer & iPad Flip Clock | Tick & Kin', heading: 'iPhone Duo Tabletop Timer & iPad Flip Clock', label: 'iPad & Duo setup', description: 'Use Tick & Kin as a native tabletop Pomodoro timer on iPhone Duo (Tabletop, Book, and Cover modes) or an offline landscape flip clock on iPad with illustrated companions.', body: ipadFlipClock, kind: 'guide', faqs: ipadDuoFaqs },
  { path: '/forest-alternative/', file: 'forest-alternative/index.html', title: 'Cozy Forest Alternative Without Subscriptions or Guilt | Tick & Kin', heading: 'Cozy Forest Alternative Without Subscriptions or Guilt', label: 'Forest alternative', description: 'Looking for a cute study timer without subscriptions, accounts, or dying-tree guilt? Tick & Kin is an offline iPhone, iPad, and iPhone Duo flip clock with animal companions—free core timer, optional one-time packs.', body: forestAlternative, kind: 'guide', faqs: forestAltFaqs },
  { path: '/visual-focus-timer/', file: 'visual-focus-timer/index.html', title: 'Offline Focus Timer With Animal Companions & Zero Guilt | Tick & Kin', heading: 'Offline Focus Timer With Animal Companions', label: 'Offline desk buddy', description: 'A study app that feels like having a calm little friend on your desk—offline animal companions, split-flap countdown, gentle voice cues in 9 languages, no account, and zero guilt if you stop.', body: visualFocusTimer, kind: 'guide', faqs: visualTimerFaqs },
  { path: '/kids-homework-timer/', file: 'kids-homework-timer/index.html', title: 'Elementary School Homework Timer & Virtual Study Buddies for Kids | Tick & Kin', heading: 'Elementary School Homework Timer & Virtual Study Buddies', label: 'Kids & homework timer', description: 'An offline Pomodoro timer and virtual study buddy for elementary school homework on iPad and iPhone. Short 5–15 minute blocks, cute animal companions, gentle voice cues, and zero ads, accounts, or subscriptions.', body: kidsHomeworkTimer, kind: 'guide', faqs: kidsHomeworkFaqs },
  { path: '/privacy/', file: 'privacy/index.html', title: 'Privacy Policy — Tick & Kin', heading: 'Privacy Policy', label: 'Privacy policy', description: 'How Tick & Kin handles local timer data, Apple purchases, Vercel website analytics, and support emails. The native app has no accounts, ads, or analytics.', body: privacy },
  { path: '/terms/', file: 'terms/index.html', title: 'Terms of Use — Tick & Kin', heading: 'Terms of Use', label: 'Terms of use', description: 'Terms for Tick & Kin, including the Apple Standard EULA, optional companion purchases, product availability, and your consumer rights.', body: terms },
  { path: '/support/', file: 'support/index.html', title: 'Support & Contact — Tick & Kin', heading: 'Support', label: 'Support', description: 'Contact Tick & Kin support. Get help with focus sessions, companion purchases, restoring purchases, voice cues, notifications, and privacy.', body: support },
  { path: '/404.html', file: '404.html', title: 'Page not found — Tick & Kin', heading: 'Page not found', label: '404 · Page not found', description: 'Find your way back to Tick & Kin.', body: () => '<p class="document-lede">This page may have moved, or the address may be mistyped.</p><a class="button" href="/">Back to home ↗</a>', noindex: true },
];
