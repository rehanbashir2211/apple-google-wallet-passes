# Apple & Google Wallet Passes

Server-side issuer for **Apple Wallet** and **Google Wallet** passes. One request builds an event ticket, signs it into a `.pkpass` package, and returns a signed **Add to Google Wallet** link for the same guest.

The pass is an event ticket or a generic credential (staff, membership, door access). It is not a card payment and it does not move money. The barcode is the thing the door scans.

Harborline Sessions in the samples is example data. Event name, venue, date, holder, colors, and identifiers all come from the caller.

## What gets issued

| Wallet | Pass | What the guest receives |
| --- | --- | --- |
| Apple Wallet | Event ticket | A signed `.pkpass` with the event name, venue, date, holder, and a QR code |
| Apple Wallet | Generic pass | A signed `.pkpass` for a staff or member credential |
| Google Wallet | Generic pass | An Add to Google Wallet link whose token contains the event, venue, date, holder, and a QR code |

Apple event tickets use the `eventTicket` pass style. Apple staff credentials use the `generic` style. Google passes use the Wallet **generic** class and object. That is the pass type this service registers with the Google Wallet API.

## Apple Wallet package

Apple Wallet only installs a pass when the package matches the PassKit layout.

1. `pass.json` describes the ticket. Field names stay in the case Apple specifies (`eventTicket`, `formatVersion`, `PKBarcodeFormatQR`).
2. Every file in the pass directory except `manifest.json` and `signature` is hashed with SHA-1. PassKit requires SHA-1 here, not SHA-256. The hashes are written to `manifest.json`.
3. The manifest is signed with the Pass Type ID certificate, the matching private key, and Apple's WWDR certificate. The signature is DER-encoded PKCS#7.
4. `pass.json`, `manifest.json`, `signature`, and the images are zipped. The archive is served as `application/vnd.apple.pkpass`.

The signer password is handed to OpenSSL through the process environment (`WALLET_PASS_KEY_PASSWORD`). It is not written into the repository and it is not placed on the command line.

Required images for a pass that installs cleanly:

- `icon.png` and `icon@2x.png`
- `logo.png` and `logo@2x.png` are included in the samples and should be replaced with the real mark

`samples/event-ticket/` and `samples/generic-pass/` are complete pass directories minus the signature. The signature and the finished `.pkpass` are produced at issue time.

## Google Wallet link

Google Wallet does not accept a raw class id as a save link. The Add to Google Wallet button is a URL of this form:

```text
https://pay.google.com/gp/v/save/<signed-jwt>
```

The service builds that JWT as RS256:

- Header `alg` is `RS256` and `typ` is `JWT`.
- Payload `iss` is the service-account email, `aud` is `google`, and `typ` is `savetowallet`.
- `iat` and `exp` are unix seconds. The token lifetime for the OAuth call is one hour.
- `payload.genericClasses` carries the event class (`reviewStatus` `UNDER_REVIEW` until Google approves it).
- `payload.genericObjects` carries the individual ticket: event name, venue, date, holder, and QR code.
- The signature is base64url, without padding.

Before the save link is minted, the service also posts the class to `https://walletobjects.googleapis.com/walletobjects/v1/genericClass`. A `200` or `201` means the class was created. A `409` means it already exists and is safe to keep using. The OAuth assertion uses the `https://www.googleapis.com/auth/wallet_object.issuer` scope.

The Google save link and the Apple package are independent. A failure on one side is returned on its own and does not discard the other.

## Repository

```text
apple-google-wallet-passes/
  index.cfm                         Issue one event ticket
  Application.cfc                   Application settings
  src/WalletPassService.cfc         Pass builders, signing, and Google Wallet calls
  tests/wallet_pass_service_test.cfm
  samples/event-ticket/             Apple event ticket plus images
  samples/generic-pass/             Apple generic credential plus images
  config/wallet.example.json        Copy to config/wallet.json
```

`src/WalletPassService.cfc` is the implementation: pass documents, SHA-1 manifests, OpenSSL signing, `.pkpass` packaging, Google class creation, and the save-link JWT. `index.cfm` is the request entry. The test file exercises the same component.

## Configuration

```text
copy config/wallet.example.json config/wallet.json
```

Fill in the values from the Apple Developer account and the Google Wallet issuer account. `config/wallet.json` is gitignored.

| Key | Purpose |
| --- | --- |
| `passTypeIdentifier` | Apple Pass Type ID, for example `pass.com.harborline.event` |
| `teamIdentifier` | Apple Team ID |
| `organizationName` | Name shown on the pass |
| `wwdrCertPath` | Apple WWDR certificate, PEM |
| `signerCertPath` | Pass Type ID certificate, PEM |
| `signerKeyPath` | Private key for that certificate, PEM |
| `signerKeyPassword` | Key password, or an empty string when the key has none |
| `opensslPath` | `openssl`, or a full path when it is not on `PATH` |
| `issuerId` | Google Wallet issuer id |
| `serviceAccountJsonPath` | Service account JSON with Wallet Objects Issuer access |
| `hexBackgroundColor` | Google pass background, for example `#1B3A4B` |
| `logoUri` | Public HTTPS logo used on the Google class. Optional |
| `origins` | Sites allowed to open the save link |
| `webServiceURL` | Optional Apple pass update endpoint. Set only together with `authenticationToken` (16 characters or more) |
| `outputDirectory` | Where `.pkpass` files are written. Empty uses `passes/` |

### Apple certificates

1. Register a Pass Type ID.
2. Create a certificate for that Pass Type ID and export the certificate and private key as PEM.
3. Download the Apple Worldwide Developer Relations (WWDR) certificate and convert it to PEM.
4. Point `signerCertPath`, `signerKeyPath`, and `wwdrCertPath` at those files.

Useful OpenSSL shapes, with your own filenames:

```text
openssl genrsa -out pass-key.pem 2048
openssl req -new -key pass-key.pem -out pass.csr
openssl x509 -inform DER -outform PEM -in pass.cer -out pass-cert.pem
```

The Google service-account key is separate. It must be PKCS#8 (`BEGIN PRIVATE KEY`), which is the format Google downloads.

### Google Wallet access

1. In Google Cloud, enable the Google Wallet API.
2. Create a service account and download its JSON key.
3. Give that account a Wallet issuer role.
4. In the Google Pay & Wallet console, invite the service account `client_email`.
5. A Google business profile is required before passes can be published beyond test users.

Keep the JSON key and the Apple private key outside this repository. Paths in `wallet.json` should point at that secret store.

## Issue a pass

Point the site root at this repository and request `index.cfm`.

Optional query parameters: `serial`, `event`, `venue`, `holder`, `date`, `relevantDate`.

The JSON response has two sides:

```json
{
  "apple": {
    "success": true,
    "passPath": "D:/passes/pass_20260618193000.pkpass",
    "errorMessage": ""
  },
  "google": {
    "classSuccess": true,
    "classId": "YOUR_GOOGLE_ISSUER_ID.event-ticket",
    "saveSuccess": true,
    "saveUrl": "https://pay.google.com/gp/v/save/...",
    "errorMessage": ""
  }
}
```

`index.cfm?download=apple&serial=HL-10001` streams the `.pkpass` when signing succeeded. The download is limited to `.pkpass` files inside the configured output directory.

Example ticket written by the entry point:

- Event: Harborline Sessions
- Venue: Pier 48
- Date: 18 Jun 2026
- Holder: Guest
- Serial / QR: `HL-10001`

Replace those with the event and the guest you are admitting. A generic staff pass is built with `buildGenericPass` in `src/WalletPassService.cfc`; the sample document is `samples/generic-pass/pass.json`.

## Tests

`tests/wallet_pass_service_test.cfm` covers the behavior that has to stay stable:

- JWT header encoding for `{"alg":"RS256","typ":"JWT"}`
- OAuth `iat` / `exp` taken from a supplied unix time, with a one-hour lifetime
- RS256 signatures verify with the matching public key
- Required pass fields, and the rule that a web service URL and token are set together
- Event tickets use `eventTicket`; generic credentials use `generic`
- QR barcodes, numeric latitudes, and JSON string escaping
- Manifest hashes are SHA-1 and do not include `manifest.json` or `signature`
- Google class responses: `200` success, `409` already exists, `400` returns the API message
- The save link is a three-segment JWT with `savetowallet`, the class, and the object — not the bare class id
- Signing without certificates fails with a certificate error
- When OpenSSL is installed at `C:\Program Files\Git\mingw64\bin\openssl.exe`, the test builds a throwaway certificate, signs a pass, and checks that the `.pkpass` is a zip archive

Request the test with the repository as the site root. A good run ends with:

```text
wallet_pass_service_test: PASS
```

The test does not call Google and does not need the real Apple certificate.

## Security

- Service-account JSON, PEM keys, certificates, and finished `.pkpass` files are gitignored.
- Do not commit `config/wallet.json`.
- Serve pass downloads only to people who are allowed to issue that ticket. `index.cfm` is an issuer entry, not a public signup form.
- Use HTTPS in production. Apple will refuse to update a pass from a plain HTTP web service.
- Rotate the Pass Type ID key and the Google service account key if either file has been copied into a chat, a ticket, or a public repository.
- Google `reviewStatus` stays `UNDER_REVIEW` until the class is approved. Test users on the issuer account can still save the pass.

## Production notes

- One Google class (`issuerId.event-ticket`) is shared by every ticket for that event series. Each guest gets a distinct object id derived from the serial number. Spaces and other unsafe characters in the serial are replaced.
- Re-issuing the same serial overwrites that guest's pass object. Use a new serial for a new admission.
- Apple package files must sit at the root of the zip. The packager zips the pass directory's contents.
- `passes/` holds generated archives and working copies. It is not source.
