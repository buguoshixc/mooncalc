// Generated from corpus/probes/m18_locale_names.results.json (Excel 2611).
struct LocaleNames {
  month_abbr : Array[String]
  month_full : Array[String]
  day_abbr : Array[String]
  day_full : Array[String]
}

fn extra_locale_names(lcid : Int) -> LocaleNames? {
  match lcid {
    0x40A => Some({
      month_abbr: ["ene.", "feb.", "mar.", "abr.", "may.", "jun.", "jul.", "ago.", "sep.", "oct.", "nov.", "dic."],
      month_full: ["enero", "febrero", "marzo", "abril", "mayo", "junio", "julio", "agosto", "septiembre", "octubre", "noviembre", "diciembre"],
      day_abbr: ["sá.", "do.", "lu.", "ma.", "mi.", "ju.", "vi."],
      day_full: ["sábado", "domingo", "lunes", "martes", "miércoles", "jueves", "viernes"],
    })
    0x416 => Some({
      month_abbr: ["jan", "fev", "mar", "abr", "mai", "jun", "jul", "ago", "set", "out", "nov", "dez"],
      month_full: ["janeiro", "fevereiro", "março", "abril", "maio", "junho", "julho", "agosto", "setembro", "outubro", "novembro", "dezembro"],
      day_abbr: ["sáb", "dom", "seg", "ter", "qua", "qui", "sex"],
      day_full: ["sábado", "domingo", "segunda-feira", "terça-feira", "quarta-feira", "quinta-feira", "sexta-feira"],
    })
    0x413 => Some({
      month_abbr: ["jan", "feb", "mrt", "apr", "mei", "jun", "jul", "aug", "sep", "okt", "nov", "dec"],
      month_full: ["januari", "februari", "maart", "april", "mei", "juni", "juli", "augustus", "september", "oktober", "november", "december"],
      day_abbr: ["za", "zo", "ma", "di", "wo", "do", "vr"],
      day_full: ["zaterdag", "zondag", "maandag", "dinsdag", "woensdag", "donderdag", "vrijdag"],
    })
    0x415 => Some({
      month_abbr: ["sty", "lut", "mar", "kwi", "maj", "cze", "lip", "sie", "wrz", "paź", "lis", "gru"],
      month_full: ["styczeń", "luty", "marzec", "kwiecień", "maj", "czerwiec", "lipiec", "sierpień", "wrzesień", "październik", "listopad", "grudzień"],
      day_abbr: ["sob.", "niedz.", "pon.", "wt.", "śr.", "czw.", "pt."],
      day_full: ["sobota", "niedziela", "poniedziałek", "wtorek", "środa", "czwartek", "piątek"],
    })
    0x41D => Some({
      month_abbr: ["jan", "feb", "mar", "apr", "maj", "jun", "jul", "aug", "sep", "okt", "nov", "dec"],
      month_full: ["januari", "februari", "mars", "april", "maj", "juni", "juli", "augusti", "september", "oktober", "november", "december"],
      day_abbr: ["lör", "sön", "mån", "tis", "ons", "tor", "fre"],
      day_full: ["lördag", "söndag", "måndag", "tisdag", "onsdag", "torsdag", "fredag"],
    })
    0x406 => Some({
      month_abbr: ["jan", "feb", "mar", "apr", "maj", "jun", "jul", "aug", "sep", "okt", "nov", "dec"],
      month_full: ["januar", "februar", "marts", "april", "maj", "juni", "juli", "august", "september", "oktober", "november", "december"],
      day_abbr: ["lø", "sø", "ma", "ti", "on", "to", "fr"],
      day_full: ["lørdag", "søndag", "mandag", "tirsdag", "onsdag", "torsdag", "fredag"],
    })
    0x414 => Some({
      month_abbr: ["jan", "feb", "mar", "apr", "mai", "jun", "jul", "aug", "sep", "okt", "nov", "des"],
      month_full: ["januar", "februar", "mars", "april", "mai", "juni", "juli", "august", "september", "oktober", "november", "desember"],
      day_abbr: ["lør", "søn", "man", "tir", "ons", "tor", "fre"],
      day_full: ["lørdag", "søndag", "mandag", "tirsdag", "onsdag", "torsdag", "fredag"],
    })
    0x40B => Some({
      month_abbr: ["tammi", "helmi", "maalis", "huhti", "touko", "kesä", "heinä", "elo", "syys", "loka", "marras", "joulu"],
      month_full: ["tammikuu", "helmikuu", "maaliskuu", "huhtikuu", "toukokuu", "kesäkuu", "heinäkuu", "elokuu", "syyskuu", "lokakuu", "marraskuu", "joulukuu"],
      day_abbr: ["la", "su", "ma", "ti", "ke", "to", "pe"],
      day_full: ["lauantai", "sunnuntai", "maanantai", "tiistai", "keskiviikko", "torstai", "perjantai"],
    })
    0x405 => Some({
      month_abbr: ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI", "XII"],
      month_full: ["leden", "únor", "březen", "duben", "květen", "červen", "červenec", "srpen", "září", "říjen", "listopad", "prosinec"],
      day_abbr: ["so", "ne", "po", "út", "st", "čt", "pá"],
      day_full: ["sobota", "neděle", "pondělí", "úterý", "středa", "čtvrtek", "pátek"],
    })
    0x408 => Some({
      month_abbr: ["Ιαν", "Φεβ", "Μαρ", "Απρ", "Μαϊ", "Ιουν", "Ιουλ", "Αυγ", "Σεπ", "Οκτ", "Νοε", "Δεκ"],
      month_full: ["Ιανουάριος", "Φεβρουάριος", "Μάρτιος", "Απρίλιος", "Μάιος", "Ιούνιος", "Ιούλιος", "Αύγουστος", "Σεπτέμβριος", "Οκτώβριος", "Νοέμβριος", "Δεκέμβριος"],
      day_abbr: ["Σαβ", "Κυρ", "Δευ", "Τρι", "Τετ", "Πεμ", "Παρ"],
      day_full: ["Σάββατο", "Κυριακή", "Δευτέρα", "Τρίτη", "Τετάρτη", "Πέμπτη", "Παρασκευή"],
    })
    0x41F => Some({
      month_abbr: ["Oca", "Şub", "Mar", "Nis", "May", "Haz", "Tem", "Ağu", "Eyl", "Eki", "Kas", "Ara"],
      month_full: ["Ocak", "Şubat", "Mart", "Nisan", "Mayıs", "Haziran", "Temmuz", "Ağustos", "Eylül", "Ekim", "Kasım", "Aralık"],
      day_abbr: ["Cmt", "Paz", "Pzt", "Sal", "Çar", "Per", "Cum"],
      day_full: ["Cumartesi", "Pazar", "Pazartesi", "Salı", "Çarşamba", "Perşembe", "Cuma"],
    })
    0x401 => Some({
      month_abbr: ["يناير", "فبراير", "مارس", "أبريل", "مايو", "يونيو", "يوليو", "أغسطس", "سبتمبر", "أكتوبر", "نوفمبر", "ديسمبر"],
      month_full: ["يناير", "فبراير", "مارس", "أبريل", "مايو", "يونيو", "يوليو", "أغسطس", "سبتمبر", "أكتوبر", "نوفمبر", "ديسمبر"],
      day_abbr: ["السبت", "الأحد", "الإثنين", "الثلاثاء", "الأربعاء", "الخميس", "الجمعة"],
      day_full: ["السبت", "الأحد", "الإثنين", "الثلاثاء", "الأربعاء", "الخميس", "الجمعة"],
    })
    0x40D => Some({
      month_abbr: ["ינו", "פבר", "מרץ", "אפר", "מאי", "יונ", "יול", "אוג", "ספט", "אוק", "נוב", "דצמ"],
      month_full: ["ינואר", "פברואר", "מרץ", "אפריל", "מאי", "יוני", "יולי", "אוגוסט", "ספטמבר", "אוקטובר", "נובמבר", "דצמבר"],
      day_abbr: ["שבת", "יום א", "יום ב", "יום ג", "יום ד", "יום ה", "יום ו"],
      day_full: ["שבת", "יום ראשון", "יום שני", "יום שלישי", "יום רביעי", "יום חמישי", "יום שישי"],
    })
    0x41E => Some({
      month_abbr: ["ม.ค.", "ก.พ.", "มี.ค.", "เม.ย.", "พ.ค.", "มิ.ย.", "ก.ค.", "ส.ค.", "ก.ย.", "ต.ค.", "พ.ย.", "ธ.ค."],
      month_full: ["มกราคม", "กุมภาพันธ์", "มีนาคม", "เมษายน", "พฤษภาคม", "มิถุนายน", "กรกฎาคม", "สิงหาคม", "กันยายน", "ตุลาคม", "พฤศจิกายน", "ธันวาคม"],
      day_abbr: ["ส.", "อา.", "จ.", "อ.", "พ.", "พฤ.", "ศ."],
      day_full: ["เสาร์", "อาทิตย์", "จันทร์", "อังคาร", "พุธ", "พฤหัสบดี", "ศุกร์"],
    })
    0x421 => Some({
      month_abbr: ["Jan", "Feb", "Mar", "Apr", "Mei", "Jun", "Jul", "Agu", "Sep", "Okt", "Nov", "Des"],
      month_full: ["Januari", "Februari", "Maret", "April", "Mei", "Juni", "Juli", "Agustus", "September", "Oktober", "November", "Desember"],
      day_abbr: ["Sab", "Mgg", "Sen", "Sel", "Rab", "Kam", "Jum"],
      day_full: ["Sabtu", "Minggu", "Senin", "Selasa", "Rabu", "Kamis", "Jumat"],
    })
    0x422 => Some({
      month_abbr: ["Січ", "Лют", "Бер", "Кві", "Тра", "Чер", "Лип", "Сер", "Вер", "Жов", "Лис", "Гру"],
      month_full: ["січень", "лютий", "березень", "квітень", "травень", "червень", "липень", "серпень", "вересень", "жовтень", "листопад", "грудень"],
      day_abbr: ["Сб", "Нд", "Пн", "Вт", "Ср", "Чт", "Пт"],
      day_full: ["субота", "неділя", "понеділок", "вівторок", "середа", "четвер", "п'ятниця"],
    })
    _ => None
  }
}
