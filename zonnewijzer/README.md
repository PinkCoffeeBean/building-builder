# Zonnewijzer – wijzerplaat voor Garmin Fenix 7S Pro Solar

![Voorbeeld](preview.png)

*(Het voorbeeld is een benadering. Op het horloge worden Garmins eigen lettertypes gebruikt.)*

## Wat staat erop
| Plek | Gegevens |
|---|---|
| Boven | Volgende zonsopkomst ▲ of zonsondergang ▼ |
| | Dag en datum |
| Midden | Tijd (uren wit, minuten in accentkleur; volgt de 12/24-uursinstelling) |
| Onder | Hartslag · Body Battery · stappen |
| | Batterij % · zonne-intensiteit % |
| Linkerrand | Batterijboog (groen > 30%, oranje > 15%, anders rood) |
| Rechterrand | Voortgang naar je stappendoel |

De accentkleur (oranje, blauw, groen, rood, paars of geel) kies je in de
Connect IQ-app op je telefoon of via de instellingen van de wijzerplaat.

## Bouwen
1. Installeer de [Connect IQ SDK](https://developer.garmin.com/connect-iq/sdk/).
   Download met de SDK Manager de SDK en het apparaat **fēnix 7S Pro**.
2. Maak eenmalig een developer key:
   ```sh
   openssl genrsa -out developer_key.pem 4096
   openssl pkcs8 -topk8 -inform PEM -outform DER -in developer_key.pem -out developer_key.der -nocrypt
   ```
3. Bouw de wijzerplaat (vanuit deze map):
   ```sh
   monkeyc -f monkey.jungle -d fenix7spro -o Zonnewijzer.prg -y developer_key.der
   ```
   Of open de map in VS Code met de *Monkey C*-extensie en kies
   **Monkey C: Build for Device**.
4. Testen in de simulator (optioneel):
   ```sh
   connectiq &
   monkeydo Zonnewijzer.prg fenix7spro
   ```

## Op je horloge zetten
1. Sluit het horloge met de USB-kabel aan op je computer. Op een Mac heb je
   daarvoor [OpenMTP](https://openmtp.ganeshrvel.com/) nodig.
2. Kopieer `Zonnewijzer.prg` naar de map `GARMIN/APPS` op het horloge.
3. Koppel het horloge los. Houd daarna op de wijzerplaat de knop ingedrukt
   (of ga naar *Wijzerplaat*) en kies **Zonnewijzer**.

> Een zelf geïnstalleerde wijzerplaat heeft geen instellingen in de
> Connect IQ-app. De accentkleur pas je dan aan via de standaardwaarde
> in `resources/settings/properties.xml` (0 = oranje … 5 = geel).
