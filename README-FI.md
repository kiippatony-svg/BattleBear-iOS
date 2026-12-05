# Battle Bear iOS 0.2.0 — Android-vertailupohja 0.9.21.81

Tämä on iOS-projekti, jonka vertailupohjana on toimittamasi Android v0.9.21.81 / 126.
Android-tiedostoja ei ole muokattu.

**ZIP sisältää lähdekoodin. Se ei ole vielä asennettava IPA eikä TestFlight-julkaisu.**
Käännös Applen Xcodella ja oikean iPhonen testit ovat tekemättä. Kaikkien toimintojen
ja ulkoasujen vastaavuutta Androidiin ei vielä voi pitää vahvistettuna.

## Tässä päivityksessä

- Raportin uudelleenskannauksen palautus, tarkat joukko-/tappiosummat ja 24 tilastoarvon tarkistus.
- OCR-aikakatkaisu, rajattu uudelleenyritys ja vanhentuneiden vastausten hylkäys.
- Puuttuvan joukkotyypin turvallinen tulkinta vertailupalkkien avulla.
- Tuloksen 3/6/10 sekunnin säilyminen sovelluksen tilanäkymässä. iOS päättää ilmoitusbannerin kestosta.
- Gen 1–17 Hero Library: 61 sankaria, alkuperäiset ikonit, skillit, widgetit ja vertailu.
- Tuna’s Wonders: Vault, 200 kysymyksen Queen’s Quiz, Crown Thief, Pearl Shop,
  asut, huoneteemat, tanssi ja Pearl Puzzle. Sisältö on paketoitu sovellukseen ja toimii ilman palvelinta.
- Alkuperäinen hyväksytty kuva-aineisto ja nykyinen Frost Pulse -musiikki.
- 19 XCTest-testiä, 13 ajettua JavaScript-testiä ja GitHub Actions -työnkulut.

Viisi Android-paketin taitoikonia oli tyhjiä. Taitojen tekstit ovat mukana, tyhjille
ikoneille ei ole tehty keksittyä korvaavaa kuvaa. Androidin testilompakon 10 000 helmeä
on säilytetty iOS:n erilliseen paikalliseen testitallennukseen.

## Ensimmäinen GitHub-käännös

1. Käytä erillistä yksityistä iOS-repositoriota.
2. Projektin sisällön pitää olla repositorion juuressa: `BattleBear.xcodeproj`,
   `App`, `Core`, `Resources`, `scripts` ja `.github` samassa tasossa.
3. Avaa Actions → **iOS build and tests** → Run workflow.
4. Tämä kääntää sovelluksen sekä broadcast-laajennuksen ja ajaa XCTest-testit
   Mac-palvelimella ilman Applen allekirjoitusta. Tuloksena on testiraportti, ei asennettava sovellus.
5. Mahdollinen käännösvirhe pitää korjata ennen allekirjoitusta tai julkaisua.

Jos lataat tiedostoja pelkällä iPhonella, älä lataa tätä ZIPiä sellaisenaan ja odota
GitHubin tunnistavan projektia automaattisesti: arkisto pitää purkaa oikeaan hakemistorakenteeseen.
Mukana olevat työnkulut edellyttävät yllä kuvattua rakennetta.

## Asennettava versio

Katso `docs/TESTFLIGHT-FI.md`. Mukana on erillinen manuaalisesti käynnistettävä
allekirjoitustyönkulku. Se rakentaa IPA:n ja voi erikseen valittuna lähettää sen
App Store Connectiin. Sitä ei ole vielä ajettu. Avaimet, sertifikaatit ja tilikohtaiset
tunnisteet asetetaan GitHubin suojattuihin asetuksiin, ei lähdekoodiin eikä keskusteluun.

## Tarkistettu ja vielä testaamatta

Paikalliset rakenne- ja kielioppitarkistukset sekä 13 pelilogiikan testiä menivät läpi.
Tunan huoneen tuotantorenderöijän kuvat tarkistettiin. Nämä eivät korvaa Xcodea,
iPhonen Vision-OCR:ää tai WebKit-näkymien laitetestausta. Katso tarkka erittely:
`docs/IOS-STATUS.md`, `docs/VALIDATION.json`, `docs/PHONE-TESTS.md`.

iOS:n ilmoitukset ja sovelluksen sisäinen karhu korvaavat tässä versiossa Androidin
pelin päällä kelluvan hahmon. Täyttä Android/iOS-vastaavuutta ei vielä väitetä.
