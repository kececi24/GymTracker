const menuToggle = document.querySelector('[data-menu-toggle]');
const navigation = document.querySelector('[data-navigation]');
const themeToggle = document.querySelector('[data-theme-toggle]');
const languageToggle = document.querySelector('[data-language-toggle]');
const descriptionMeta = document.querySelector('meta[name="description"]');
const themeMeta = document.querySelector('meta[name="theme-color"]');
const homeLink = document.querySelector('[data-reload-home]');

const english = {
  title: document.title,
  description: descriptionMeta.content,
  text: Object.fromEntries(
    [...document.querySelectorAll('[data-i18n]')].map((element) => [element.dataset.i18n, element.textContent])
  ),
  aria: Object.fromEntries(
    [...document.querySelectorAll('[data-i18n-aria]')].map((element) => [element.dataset.i18nAria, element.getAttribute('aria-label')])
  ),
  alt: Object.fromEntries(
    [...document.querySelectorAll('[data-i18n-alt]')].map((element) => [element.dataset.i18nAlt, element.getAttribute('alt')])
  ),
};

const turkish = {
  title: 'GymTracker — Bugünün antrenmanı, yarının gelişimi',
  description: 'Antrenman, vücut ölçüleri ve gelişim takibi için gerçek GymTracker uygulama ekranlarını keşfet.',
  text: {
    skip: 'Ana içeriğe geç',
    navFeatures: 'Kişiselleştirme',
    navHow: 'Gelişim',
    navPreview: 'Antrenman',
    navStart: 'Uygulama hakkında',
    heroEyebrow: 'GERÇEK UYGULAMA EKRANLARI',
    heroLead: 'Bugünün antrenmanı.',
    heroAccent: 'Yarının gelişimi.',
    heroDescription: 'Antrenmanın, haftalık kas odağın ve gelişimin bir arada. Aşağıda gerçek GymTracker ekranlarını incele.',
    heroPrimary: 'Ekranları keşfet',
    heroSecondary: 'Gelişimi gör',
    heroNote: 'Flutter uygulamasından alındı · demo verileri',
    homeCaptionTitle: 'ANA SAYFA',
    homeCaptionText: 'Günün antrenmanları, haftalık etkinlik, kas odağı.',
    previewKicker: 'KONTROL PANELİN',
    previewTitle: 'Bugüne hazır mısın?',
    sessionsWeek: 'Bu haftaki seanslar',
    workoutsLogged: 'Kaydedilen antrenmanlar',
    upNext: 'SIRADAKİ · BUGÜN',
    upperBody: 'Üst vücut kuvvet antrenmanı',
    planned: 'Planlandı',
    benchPress: 'Bench press',
    seatedRow: 'Oturarak kürek çekiş',
    shoulderPress: 'Omuz press',
    strengthProgram: 'Kuvvet programı',
    exerciseCount: '3 egzersiz',
    lastSession: 'Son antrenman kaydedildi',
    keepMomentum: 'Temponu sürdür',
    previewCaption: 'Temsili önizleme · örnek antrenman verileri',
    featuresKicker: 'KİŞİSELLEŞTİRME',
    featuresTitle: 'Vücut ölçülerini ayarla.',
    featuresDescription: 'Kol, göğüs ve boy gibi ölçülerini ayarla. Gelişimini karşılaştırmak için fotoğraf yükleyebilirsin; fotoğraflardan kişisel bir 3D avatar oluşturma özelliği planlanıyor.',
    personalPointOne: 'Vücut ölçülerini ayarla',
    personalPointTwo: 'Gelişimini karşılaştırmak için fotoğraf yükle',
    personalPointThree: 'Fotoğraflardan kişisel 3D avatar oluşturma — planlanıyor',
    personalStatus: 'FOTOĞRAFA DAYALI 3D AVATAR · PLANLANIYOR',
    workoutKicker: 'ANTRENMAN KAYDI',
    workoutTitle: 'Her setin bir yeri var.',
    workoutText: 'Antrenman süresini ve planlanan süreyi takip ederken her hareketin ağırlığını, tekrarını ve tamamlanan setlerini bir arada gör.',
    workoutPointOne: 'Antrenman süresini takip et',
    workoutPointTwo: 'Her setin ağırlığını ve tekrarını incele',
    workoutPointThree: 'Tamamladığın setleri işaretle',
    workoutCaption: 'Güncel uygulamadaki antrenman ekranı · demo verileri',
    featurePlanTitle: 'Bir amaçla planla',
    featurePlanText: 'Programlarını düzenle ve sıradaki adımını bilmek için antrenmanlarını takvimine ekle.',
    featureLogTitle: 'Her seti kaydet',
    featureLogText: 'Antrenman sırasında egzersizlerini, tekrarlarını ve ağırlıklarını kaydet. Yaptıklarını daha sonra kolayca incele.',
    featureProgressTitle: 'Gelişimini gör',
    featureProgressText: 'Tamamladığın antrenmanlara dönüp bak ve ilerlemene yardımcı olan düzeni fark et.',
    flowKicker: 'GELİŞİM TAKİBİ',
    flowTitle: 'Sayıların arkasındaki emeği gör.',
    flowText: 'Kas grubu hacmini ve hareket bazındaki değişimi aynı ekranda incele. Örnek ekran, Bench Press ve Deadlift için sekiz haftalık gelişimi gösteriyor.',
    progressPointOne: 'Kas grubu hacmi tek bakışta',
    progressPointTwo: 'Hareket bazlı gelişim grafikleri',
    progressPointThree: 'Sekiz haftalık gelişim görünümü',
    progressCaption: 'Güncel uygulamadaki gelişim ekranı · demo verileri',
    stepPlan: 'Bir plan seç',
    stepSchedule: 'Antrenmanını planla',
    stepLog: 'Antrenmanını kaydet',
    closingKicker: 'GYMTRACKER',
    closingTitle: 'Antrenmanı planla. Emeğini kaydet. Gelişimini anla.',
    closingText: 'Bu ekranlar güncel Flutter projesinden alındı. Fotoğraflardan 3D avatar oluşturma özelliği planlanıyor.',
    closingButton: 'Uygulama ekranlarına dön',
    footerTagline: 'Antrenmanını planla. Emeğini takip et.',
    footerNote: 'Fitness planlama ve antrenman takibi',
  },
  aria: {
    reloadHome: 'GymTracker ana sayfasını yeniden yükle',
    brandHome: 'GymTracker ana sayfası',
    mainNavigation: 'Ana gezinme',
    previewDescription: 'Planlanmış bir kuvvet antrenmanını, son etkinlikleri ve tamamlanan antrenmanı gösteren temsili GymTracker kontrol paneli',
    trainingFlow: 'Antrenman akışı',
  },
  alt: {
    homeAlt: 'Günün antrenmanlarını ve kas odağını gösteren GymTracker ana ekranı',
    workoutAlt: 'Zamanlayıcı ve egzersiz setleri bulunan GymTracker antrenman ekranı',
    progressAlt: 'Kas hacmi radar grafiği ve hareket grafikleri bulunan GymTracker gelişim ekranı',
  },
};

let language = 'en';

function updateThemeToggle() {
  if (!themeToggle) return;
  const isLight = document.documentElement.dataset.theme === 'light';
  themeToggle.setAttribute('aria-checked', String(isLight));
  themeToggle.setAttribute('aria-label', language === 'tr' ? 'Açık mod' : 'Light mode');
  themeToggle.querySelector('[data-theme-label]').textContent = isLight
    ? (language === 'tr' ? 'Koyu mod' : 'Dark mode')
    : (language === 'tr' ? 'Açık mod' : 'Light mode');
  themeMeta.content = isLight ? '#F3F3F7' : '#080810';
  document.querySelectorAll('[data-dark-src][data-light-src]').forEach((image) => {
    const source = isLight ? image.dataset.lightSrc : image.dataset.darkSrc;
    if (image.getAttribute('src') !== source) image.src = source;
  });
}

function updateMenuLabel() {
  if (!menuToggle) return;
  const isOpen = menuToggle.getAttribute('aria-expanded') === 'true';
  menuToggle.setAttribute('aria-label', language === 'tr'
    ? (isOpen ? 'Gezinme menüsünü kapat' : 'Gezinme menüsünü aç')
    : (isOpen ? 'Close navigation menu' : 'Open navigation menu'));
}

function applyLanguage(nextLanguage) {
  language = nextLanguage === 'tr' ? 'tr' : 'en';
  document.documentElement.lang = language;
  const content = language === 'tr' ? turkish : english;
  document.title = content.title;
  descriptionMeta.content = content.description;
  document.querySelectorAll('[data-i18n]').forEach((element) => {
    element.textContent = content.text[element.dataset.i18n];
  });
  document.querySelectorAll('[data-i18n-aria]').forEach((element) => {
    element.setAttribute('aria-label', content.aria[element.dataset.i18nAria]);
  });
  document.querySelectorAll('[data-i18n-alt]').forEach((element) => {
    element.setAttribute('alt', content.alt[element.dataset.i18nAlt]);
  });
  languageToggle.querySelector('[data-language-label]').textContent = language === 'tr' ? 'EN' : 'TR';
  languageToggle.setAttribute('aria-label', language === 'tr' ? 'İngilizceye geç' : 'Switch to Turkish');
  updateThemeToggle();
  updateMenuLabel();
}

let savedLanguage = 'en';
try { savedLanguage = localStorage.getItem('gymtracker-language') || 'en'; } catch { /* Use English when storage is unavailable. */ }
applyLanguage(savedLanguage);

homeLink?.addEventListener('click', (event) => {
  if (event.button === 0 && !event.metaKey && !event.ctrlKey && !event.shiftKey && !event.altKey) {
    event.preventDefault();
    window.location.reload();
  }
});

languageToggle?.addEventListener('click', () => {
  const nextLanguage = language === 'tr' ? 'en' : 'tr';
  applyLanguage(nextLanguage);
  try { localStorage.setItem('gymtracker-language', nextLanguage); } catch { /* Keep the choice for this page only. */ }
});

themeToggle?.addEventListener('click', () => {
  const nextTheme = document.documentElement.dataset.theme === 'light' ? 'dark' : 'light';
  document.documentElement.dataset.theme = nextTheme;
  try { localStorage.setItem('gymtracker-theme', nextTheme); } catch { /* Keep the choice for this page only. */ }
  updateThemeToggle();
});

if (menuToggle && navigation) {
  menuToggle.addEventListener('click', () => {
    const isOpen = menuToggle.getAttribute('aria-expanded') === 'true';
    menuToggle.setAttribute('aria-expanded', String(!isOpen));
    navigation.classList.toggle('is-open', !isOpen);
    updateMenuLabel();
  });

  navigation.addEventListener('click', (event) => {
    if (event.target.closest('a')) {
      menuToggle.setAttribute('aria-expanded', 'false');
      navigation.classList.remove('is-open');
      updateMenuLabel();
    }
  });
}
