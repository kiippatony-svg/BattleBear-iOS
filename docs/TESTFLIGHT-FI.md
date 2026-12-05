# GitHub → allekirjoitettu iOS → TestFlight

Tämä ohje koskee vain iOS:ää. Aloita unsigned `iOS build and tests` -ajolla ja korjaa
virheet ennen seuraavaa vaihetta. v7.1:n iPhone-simulaattoritestit läpäistiin GitHub Actions -ajossa #5 (26 XCTest-testiä).

## Tilikohtainen valmistelu

Apple Developer -jäsenyyden pitää olla aktivoitu. Rekisteröi sovelluksen Bundle ID,
sitä vastaava `.broadcast`-laajennuksen Bundle ID ja yhteinen App Group. Molemmille
tunnisteille pitää liittää sama App Group. Luo App Store Connectiin iOS-sovelluksen
merkintä käyttäen täsmälleen samaa sovelluksen Bundle ID:tä.

Signed-työnkulku käyttää manuaalista allekirjoitusta. Se tarvitsee Apple Distribution
-sertifikaatin yksityisine avaimineen P12-muodossa sekä kaksi App Store -jakeluprofiilia
(sovellus ja laajennus). Niiden luominen on oma tilikohtainen vaihe; ZIP ei sisällä niitä.
Älä käytä Androidin keystorea äläkä poista toimivaa sertifikaattia.

GitHub: Settings → Environments → `ios-release`.

Variables:
- `APPLE_TEAM_ID`: oma 10-merkkinen Team ID.
- `BUNDLE_ID_PREFIX`: rekisteröity sovellustunniste, esimerkiksi oma käänteinen verkkotunnus.
- `APP_GROUP_ID`: molemmille tunnisteille rekisteröity App Group.

Secrets:
- `IOS_DISTRIBUTION_P12_BASE64`: distribution-P12 Base64-muodossa, ilman rivinvaihtoja.
- `IOS_CERTIFICATE_PASSWORD`: P12:n salasana.
- `IOS_APP_PROFILE_BASE64`: sovelluksen App Store -profiili Base64-muodossa.
- `IOS_BROADCAST_PROFILE_BASE64`: laajennuksen App Store -profiili Base64-muodossa.
- Vain lähettämiseen: `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_PRIVATE_KEY` (App Store Connect
  -tiimiavaimen koko P8-sisältö, oikeus lähettää buildeja).

## Ajo

Release-readiness tarkistaa vain vaadittujen asetusten olemassaolon, tulostamatta arvoja. Jos allekirjoitustiedot puuttuvat, IPA-käännös ohitetaan. ios-workflow-recovery-haaran allekirjoitustyönkulun päivitys käynnistää tarkistuksen; automaattiajo ei lähetä mitään Applelle.

Actions → **iOS signed build and optional TestFlight upload** → Run workflow.
Ensimmäisellä kerralla jätä upload pois: testit ajetaan, sovellus arkistoidaan ja IPA
viedään ladattavaksi artefaktiksi. IPA tarvitsee hyväksytyn jakelutavan; se ei asennu
suoraan iPhonen Tiedostot-sovelluksesta.

Kun TestFlight on tarkoitus ottaa käyttöön, valitse upload. Työnkulku ajaa testit
uudelleen ja lähettää uuden onnistuneen buildin App Store Connectiin. GitHub-ajon
numero on build-numero, joten saman työnkulun uusinta voi vaatia uuden manuaalisen
ajon, jos numero on jo lähetetty. Apple käsittelee buildin; täytä mahdolliset
vientiselvitykset ja lisää testaaja/testiryhmä App Store Connectissa. TestFlight-linkki
syntyy vasta näiden vaiheiden jälkeen. Ulkoisen testauksen arviointi on Applen käsissä.

## Rajoitus

Maksullinen jäsenyys ei korvaa sertifikaattien, profiilien, App Groupin tai App Store
Connect -sovelluksen määrityksiä. Allekirjoitusta ei ole testattu käyttäjän tilillä.
Älä lähetä salasanoja tai yksityisiä avaimia keskusteluun.
