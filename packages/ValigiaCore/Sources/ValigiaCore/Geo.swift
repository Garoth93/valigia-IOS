import Foundation

// Countries table and continents from Ricettario (Ricette-IOS, Geo.swift).

public enum Continent: String, Codable, CaseIterable, Sendable {
    case europe = "EU", asia = "AS", africa = "AF", northAmerica = "NA", southAmerica = "SA", oceania = "OC"

    public var title: String {
        switch self {
        case .europe: return "Europa"
        case .asia: return "Asia"
        case .africa: return "Africa"
        case .northAmerica: return "Nord e Centro America"
        case .southAmerica: return "Sud America"
        case .oceania: return "Oceania"
        }
    }
}

/// A country of the world: ISO 3166-1 alpha-2 code, Italian name, a
/// central point for the map (lat/lon, approximate) and continent.
public struct Country: Equatable, Hashable, Identifiable, Sendable {
    public var code: String
    public var name: String
    public var latitude: Double
    public var longitude: Double
    public var continent: Continent
    public var id: String { code }

    /// 🇮🇹 from "IT".
    public var flag: String {
        code.uppercased().unicodeScalars.compactMap { UnicodeScalar(127_397 + $0.value) }.map { String($0) }.joined()
    }
}

public enum Geo {
    /// Sovereign states (UN members + observers) and a few widely used
    /// territories. `code|name|lat|lon|continent`.
    static let table = """
    AF|Afghanistan|33.9|67.7|AS
    AL|Albania|41.2|20.2|EU
    DZ|Algeria|28.0|1.7|AF
    AD|Andorra|42.5|1.5|EU
    AO|Angola|-11.2|17.9|AF
    AG|Antigua e Barbuda|17.1|-61.8|NA
    SA|Arabia Saudita|23.9|45.1|AS
    AR|Argentina|-38.4|-63.6|SA
    AM|Armenia|40.1|45.0|AS
    AU|Australia|-25.3|133.8|OC
    AT|Austria|47.5|14.6|EU
    AZ|Azerbaigian|40.1|47.6|AS
    BS|Bahamas|25.0|-77.4|NA
    BH|Bahrein|26.0|50.6|AS
    BD|Bangladesh|23.7|90.4|AS
    BB|Barbados|13.2|-59.5|NA
    BE|Belgio|50.5|4.5|EU
    BZ|Belize|17.2|-88.5|NA
    BJ|Benin|9.3|2.3|AF
    BT|Bhutan|27.5|90.4|AS
    BY|Bielorussia|53.7|28.0|EU
    BO|Bolivia|-16.3|-63.6|SA
    BA|Bosnia ed Erzegovina|43.9|17.7|EU
    BW|Botswana|-22.3|24.7|AF
    BR|Brasile|-14.2|-51.9|SA
    BN|Brunei|4.5|114.7|AS
    BG|Bulgaria|42.7|25.5|EU
    BF|Burkina Faso|12.2|-1.6|AF
    BI|Burundi|-3.4|29.9|AF
    KH|Cambogia|12.6|105.0|AS
    CM|Camerun|7.4|12.4|AF
    CA|Canada|56.1|-106.3|NA
    CV|Capo Verde|16.0|-24.0|AF
    TD|Ciad|15.5|18.7|AF
    CL|Cile|-35.7|-71.5|SA
    CN|Cina|35.9|104.2|AS
    CY|Cipro|35.1|33.4|EU
    CO|Colombia|4.6|-74.3|SA
    KM|Comore|-11.9|43.9|AF
    CG|Congo|-0.2|15.8|AF
    CD|Repubblica Democratica del Congo|-4.0|21.8|AF
    KP|Corea del Nord|40.3|127.5|AS
    KR|Corea del Sud|35.9|127.8|AS
    CI|Costa d'Avorio|7.5|-5.5|AF
    CR|Costa Rica|9.7|-83.8|NA
    HR|Croazia|45.1|15.2|EU
    CU|Cuba|21.5|-77.8|NA
    DK|Danimarca|56.3|9.5|EU
    DM|Dominica|15.4|-61.4|NA
    EC|Ecuador|-1.8|-78.2|SA
    EG|Egitto|26.8|30.8|AF
    SV|El Salvador|13.8|-88.9|NA
    AE|Emirati Arabi Uniti|23.4|53.8|AS
    ER|Eritrea|15.2|39.8|AF
    EE|Estonia|58.6|25.0|EU
    SZ|Eswatini|-26.5|31.5|AF
    ET|Etiopia|9.1|40.5|AF
    FJ|Figi|-17.7|178.1|OC
    PH|Filippine|12.9|121.8|AS
    FI|Finlandia|61.9|25.7|EU
    FR|Francia|46.2|2.2|EU
    GA|Gabon|-0.8|11.6|AF
    GM|Gambia|13.4|-15.3|AF
    GE|Georgia|42.3|43.4|AS
    DE|Germania|51.2|10.5|EU
    GH|Ghana|7.9|-1.0|AF
    JM|Giamaica|18.1|-77.3|NA
    JP|Giappone|36.2|138.3|AS
    DJ|Gibuti|11.8|42.6|AF
    JO|Giordania|30.6|36.2|AS
    GR|Grecia|39.1|21.8|EU
    GD|Grenada|12.1|-61.7|NA
    GT|Guatemala|15.8|-90.2|NA
    GN|Guinea|9.9|-9.7|AF
    GW|Guinea-Bissau|11.8|-15.2|AF
    GQ|Guinea Equatoriale|1.7|10.3|AF
    GY|Guyana|4.9|-58.9|SA
    HT|Haiti|19.0|-72.3|NA
    HN|Honduras|15.2|-86.2|NA
    HK|Hong Kong|22.3|114.2|AS
    IN|India|20.6|79.0|AS
    ID|Indonesia|-0.8|113.9|AS
    IR|Iran|32.4|53.7|AS
    IQ|Iraq|33.2|43.7|AS
    IE|Irlanda|53.4|-8.2|EU
    IS|Islanda|65.0|-19.0|EU
    MH|Isole Marshall|7.1|171.2|OC
    SB|Isole Salomone|-9.6|160.2|OC
    IL|Israele|31.0|34.9|AS
    IT|Italia|42.8|12.6|EU
    KZ|Kazakistan|48.0|66.9|AS
    KE|Kenya|-0.0|37.9|AF
    KG|Kirghizistan|41.2|74.8|AS
    KI|Kiribati|1.9|-157.4|OC
    XK|Kosovo|42.6|20.9|EU
    KW|Kuwait|29.3|47.5|AS
    LA|Laos|19.9|102.5|AS
    LS|Lesotho|-29.6|28.2|AF
    LV|Lettonia|56.9|24.6|EU
    LB|Libano|33.9|35.9|AS
    LR|Liberia|6.4|-9.4|AF
    LY|Libia|26.3|17.2|AF
    LI|Liechtenstein|47.2|9.6|EU
    LT|Lituania|55.2|23.9|EU
    LU|Lussemburgo|49.8|6.1|EU
    MK|Macedonia del Nord|41.6|21.7|EU
    MG|Madagascar|-18.8|46.9|AF
    MW|Malawi|-13.3|34.3|AF
    MY|Malesia|4.2|102.0|AS
    MV|Maldive|3.2|73.2|AS
    ML|Mali|17.6|-4.0|AF
    MT|Malta|35.9|14.4|EU
    MA|Marocco|31.8|-7.1|AF
    MR|Mauritania|21.0|-10.9|AF
    MU|Mauritius|-20.3|57.6|AF
    MX|Messico|23.6|-102.6|NA
    FM|Micronesia|7.4|150.6|OC
    MD|Moldavia|47.4|28.4|EU
    MC|Monaco|43.7|7.4|EU
    MN|Mongolia|46.9|103.8|AS
    ME|Montenegro|42.7|19.4|EU
    MZ|Mozambico|-18.7|35.5|AF
    MM|Myanmar|21.9|95.96|AS
    NA|Namibia|-22.96|18.5|AF
    NR|Nauru|-0.5|166.9|OC
    NP|Nepal|28.4|84.1|AS
    NI|Nicaragua|12.9|-85.2|NA
    NE|Niger|17.6|8.1|AF
    NG|Nigeria|9.1|8.7|AF
    NO|Norvegia|60.5|8.5|EU
    NZ|Nuova Zelanda|-40.9|174.9|OC
    OM|Oman|21.5|55.9|AS
    NL|Paesi Bassi|52.1|5.3|EU
    PK|Pakistan|30.4|69.3|AS
    PW|Palau|7.5|134.6|OC
    PS|Palestina|31.9|35.2|AS
    PA|Panama|8.5|-80.8|NA
    PG|Papua Nuova Guinea|-6.3|143.96|OC
    PY|Paraguay|-23.4|-58.4|SA
    PE|Perù|-9.2|-75.0|SA
    PL|Polonia|51.9|19.1|EU
    PT|Portogallo|39.4|-8.2|EU
    PR|Porto Rico|18.2|-66.6|NA
    QA|Qatar|25.4|51.2|AS
    GB|Regno Unito|54.0|-2.5|EU
    CZ|Repubblica Ceca|49.8|15.5|EU
    CF|Repubblica Centrafricana|6.6|20.9|AF
    DO|Repubblica Dominicana|18.7|-70.2|NA
    RO|Romania|45.9|25.0|EU
    RW|Ruanda|-1.9|29.9|AF
    RU|Russia|61.5|105.3|EU
    KN|Saint Kitts e Nevis|17.3|-62.7|NA
    LC|Santa Lucia|13.9|-61.0|NA
    VC|Saint Vincent e Grenadine|13.3|-61.2|NA
    WS|Samoa|-13.8|-172.1|OC
    SM|San Marino|43.9|12.5|EU
    ST|São Tomé e Príncipe|0.2|6.6|AF
    SN|Senegal|14.5|-14.5|AF
    RS|Serbia|44.0|21.0|EU
    SC|Seychelles|-4.7|55.5|AF
    SL|Sierra Leone|8.5|-11.8|AF
    SG|Singapore|1.35|103.8|AS
    SY|Siria|34.8|39.0|AS
    SK|Slovacchia|48.7|19.7|EU
    SI|Slovenia|46.2|14.99|EU
    SO|Somalia|5.2|46.2|AF
    ES|Spagna|40.5|-3.7|EU
    LK|Sri Lanka|7.9|80.8|AS
    US|Stati Uniti|37.1|-95.7|NA
    ZA|Sudafrica|-30.6|22.9|AF
    SD|Sudan|12.9|30.2|AF
    SS|Sudan del Sud|6.9|31.3|AF
    SR|Suriname|3.9|-56.0|SA
    SE|Svezia|60.1|18.6|EU
    CH|Svizzera|46.8|8.2|EU
    TJ|Tagikistan|38.9|71.3|AS
    TW|Taiwan|23.7|121.0|AS
    TZ|Tanzania|-6.4|34.9|AF
    TH|Thailandia|15.9|100.99|AS
    TL|Timor Est|-8.9|125.7|AS
    TG|Togo|8.6|0.8|AF
    TO|Tonga|-21.2|-175.2|OC
    TT|Trinidad e Tobago|10.7|-61.2|NA
    TN|Tunisia|33.9|9.5|AF
    TR|Turchia|38.96|35.2|AS
    TM|Turkmenistan|38.97|59.6|AS
    TV|Tuvalu|-7.1|177.6|OC
    UA|Ucraina|48.4|31.2|EU
    UG|Uganda|1.4|32.3|AF
    HU|Ungheria|47.2|19.5|EU
    UY|Uruguay|-32.5|-55.8|SA
    UZ|Uzbekistan|41.4|64.6|AS
    VU|Vanuatu|-15.4|166.96|OC
    VA|Città del Vaticano|41.9|12.45|EU
    VE|Venezuela|6.4|-66.6|SA
    VN|Vietnam|14.1|108.3|AS
    YE|Yemen|15.6|48.5|AS
    ZM|Zambia|-13.1|27.8|AF
    ZW|Zimbabwe|-19.0|29.2|AF
    """

    public static let countries: [Country] = table.split(separator: "\n").compactMap { raw in
        let f = raw.split(separator: "|").map { String($0).trimmingCharacters(in: .whitespaces) }
        guard f.count == 5, let lat = Double(f[2]), let lon = Double(f[3]), let c = Continent(rawValue: f[4]) else { return nil }
        return Country(code: f[0], name: f[1], latitude: lat, longitude: lon, continent: c)
    }.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }

    static let byCode: [String: Country] = Dictionary(countries.map { ($0.code, $0) }, uniquingKeysWith: { a, _ in a })

    public static func country(_ code: String?) -> Country? { code.flatMap { byCode[$0.uppercased()] } }

    /// 🇮🇹 from "IT" (also for codes missing from the table).
    public static func flag(_ code: String) -> String {
        let up = code.uppercased()
        guard up.count == 2, up.unicodeScalars.allSatisfy({ (65...90).contains($0.value) }) else { return "🏳️" }
        return up.unicodeScalars.compactMap { UnicodeScalar(127_397 + $0.value) }.map { String($0) }.joined()
    }
}
