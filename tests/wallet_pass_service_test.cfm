<cfsetting showdebugoutput="false">
<cfset service = new src.WalletPassService()>

<cffunction name="check" returntype="void" output="false">
	<cfargument name="condition" type="boolean" required="true">
	<cfargument name="message" type="string" required="true">
	<cfif NOT arguments.condition>
		<cfthrow type="WalletPassTest" message="#arguments.message#">
	</cfif>
</cffunction>

<cffunction name="textOf" returntype="string" output="false">
	<cfargument name="bytes" type="any" required="true">
	<cfreturn createObject("java", "java.lang.String").init(arguments.bytes, "UTF-8")>
</cffunction>

<cfset header = createObject("java", "java.util.LinkedHashMap").init()>
<cfset header.put("alg", "RS256")>
<cfset header.put("typ", "JWT")>
<cfset check(service.base64UrlEncode(service.toJson(header)) EQ "eyJhbGciOiJSUzI1NiIsInR5cCI6IkpXVCJ9", "JWT header encoding drifted: " & service.toJson(header))>

<cfset claims = service.buildOAuthClaims("svc@example.com", 1700000000)>
<cfset check(claims.get("iat") EQ 1700000000, "OAuth iat must be the supplied unix time")>
<cfset check(claims.get("exp") EQ 1700003600, "OAuth exp must be iat plus 3600 seconds")>
<cfset check(claims.get("scope") EQ "https://www.googleapis.com/auth/wallet_object.issuer", "OAuth scope")>
<cfset check(claims.get("aud") EQ "https://oauth2.googleapis.com/token", "OAuth audience")>

<cfset generator = createObject("java", "java.security.KeyPairGenerator").getInstance("RSA")>
<cfset generator.initialize(2048)>
<cfset pair = generator.generateKeyPair()>
<cfset pemBody = createObject("java", "java.util.Base64").getMimeEncoder(64, toString(chr(10)).getBytes("UTF-8")).encodeToString(pair.getPrivate().getEncoded())>
<cfset pem = "-----BEGIN PRIVATE KEY-----#chr(10)##pemBody##chr(10)#-----END PRIVATE KEY-----">
<cfset token = service.buildJwt(header, claims, pem)>
<cfset parts = listToArray(token, ".")>
<cfset check(arrayLen(parts) EQ 3, "JWT must have three segments")>
<cfset check(parts[1] EQ "eyJhbGciOiJSUzI1NiIsInR5cCI6IkpXVCJ9", "JWT header segment")>
<cfset verifier = createObject("java", "java.security.Signature").getInstance("SHA256withRSA")>
<cfset verifier.initVerify(pair.getPublic())>
<cfset verifier.update(toString(parts[1] & "." & parts[2]).getBytes("UTF-8"))>
<cfset check(verifier.verify(service.base64UrlDecode(parts[3])), "RS256 signature did not verify")>

<cftry>
	<cfset service.buildEventTicket({"organizationName" = "Harborline"})>
	<cfset check(false, "Missing pass fields must fail")>
	<cfcatch type="WalletPass">
		<cfset check(findNoCase("passTypeIdentifier", cfcatch.message) GT 0, cfcatch.message)>
	</cfcatch>
</cftry>

<cftry>
	<cfset service.buildEventTicket({
		"passTypeIdentifier" = "pass.com.harborline.event",
		"teamIdentifier" = "YOURTEAMID",
		"organizationName" = "Harborline",
		"serialNumber" = "HL-10001",
		"eventName" = "Harborline Sessions",
		"venue" = "Pier 48",
		"webServiceURL" = "https://example.com/passes"
	})>
	<cfset check(false, "A web service URL without a token must fail")>
	<cfcatch type="WalletPass">
		<cfset check(findNoCase("authenticationToken", cfcatch.message) GT 0, cfcatch.message)>
	</cfcatch>
</cftry>

<cfset eventPass = service.buildEventTicket({
	"passTypeIdentifier" = "pass.com.harborline.event",
	"teamIdentifier" = "YOURTEAMID",
	"organizationName" = "Harborline",
	"serialNumber" = "HL-10001",
	"eventName" = 'Harbor "Night" Sessions',
	"venue" = "Pier 48",
	"eventDate" = "18 Jun 2026",
	"holder" = "Guest",
	"latitude" = "37.7756",
	"longitude" = "-122.3913"
})>
<cfset eventJson = service.toJson(eventPass)>
<cfset check(find('"formatVersion":1', eventJson) GT 0, eventJson)>
<cfset check(find('"eventTicket"', eventJson) GT 0, "Event pass must use the eventTicket style")>
<cfset check(find('"PKBarcodeFormatQR"', eventJson) GT 0, "Event pass must include a QR barcode")>
<cfset check(find('"latitude":37.7756', eventJson) GT 0, eventJson)>
<cfset check(findNoCase("webServiceURL", eventJson) EQ 0, "Blank web service fields must be omitted")>
<cfset check(find('Harbor \"Night\" Sessions', eventJson) GT 0, eventJson)>

<cfset genericPass = service.buildGenericPass({
	"passTypeIdentifier" = "pass.com.harborline.staff",
	"teamIdentifier" = "YOURTEAMID",
	"organizationName" = "Harborline",
	"serialNumber" = "STF-001",
	"holderName" = "Avery Chen",
	"role" = "Door lead"
})>
<cfset genericJson = service.toJson(genericPass)>
<cfset check(find('"generic"', genericJson) GT 0, "Generic pass must use the generic style")>
<cfset check(find("eventTicket", genericJson) EQ 0, "Generic pass must not be an event ticket")>
<cfset check(find('"Avery Chen"', genericJson) GT 0, genericJson)>

<cfset passDir = getTempDirectory() & "wallet-pass-" & createUUID()>
<cfset directoryCreate(passDir)>
<cfset passBytes = createObject("java", "java.io.FileOutputStream").init(passDir & "/pass.json")>
<cfset passBytes.write(toString("wallet").getBytes("UTF-8"))>
<cfset passBytes.close()>
<cfset fileWrite(passDir & "/signature", "skip-me")>
<cfset fileWrite(passDir & "/manifest.json", "skip-me")>
<cfset manifest = service.buildManifest(passDir)>
<cfset check(manifest.size() EQ 1, "Manifest must ignore signature and manifest.json")>
<cfset check(manifest.get("pass.json") EQ "c307b632ca379cb7df9cf79d98584204568f2197", "SHA-1 of pass.json drifted: " & manifest.get("pass.json"))>

<cfset created = service.interpretGoogleClassResponse(200, '{"id":"issuer.event-ticket"}')>
<cfset check(isBoolean(created.get("success")) AND created.get("success"), "HTTP 200 must mark the class call successful")>
<cfset check(created.get("classId") EQ "issuer.event-ticket", "Class id was not read from the response")>
<cfset exists = service.interpretGoogleClassResponse(409, '{"error":{"message":"already exists"}}')>
<cfset check(isBoolean(exists.get("success")) AND exists.get("success"), "HTTP 409 means the class already exists and is usable")>
<cfset rejected = service.interpretGoogleClassResponse(400, '{"error":{"message":"issuer invalid"}}')>
<cfset check(NOT (isBoolean(rejected.get("success")) AND rejected.get("success")), "HTTP 400 must fail")>
<cfset check(rejected.get("errorMessage") EQ "issuer invalid", rejected.get("errorMessage"))>

<cfset classBody = service.buildGoogleClass(issuerId="issuer-1", classSuffix="event-ticket", issuerName="Harborline")>
<cfset googleObject = service.buildGoogleEventObject(
	issuerId="issuer-1",
	serialNumber="HL 10001",
	organizationName="Harborline",
	eventName="Harborline Sessions",
	venue="Pier 48",
	eventDate="18 Jun 2026"
)>
<cfset check(googleObject.get("id") EQ "issuer-1.HL_10001", "Object ids must replace spaces")>
<cfset check(classBody.get("reviewStatus") EQ "UNDER_REVIEW", "Google class review status")>
<cfset save = service.buildSaveToWalletUrl(pem, "issuer@example.com", googleObject, classBody, ["https://example.com"], 1700000000)>
<cfset saveUrl = toString(save.get("passURL"))>
<cfset savePrefix = "https://pay.google.com/gp/v/save/">
<cfset check(left(saveUrl, len(savePrefix)) EQ savePrefix, saveUrl)>
<cfset saveToken = listLast(saveUrl, "/")>
<cfset check(saveToken NEQ "issuer-1.event-ticket", "Save link must be a signed JWT, not the class id")>
<cfset check(listLen(saveToken, ".") EQ 3, "Save token must be a JWT")>
<cfset savePayload = textOf(service.base64UrlDecode(listGetAt(saveToken, 2, ".")))>
<cfset check(find('"typ":"savetowallet"', savePayload) GT 0, savePayload)>
<cfset check(find('"genericObjects"', savePayload) GT 0, "Save token must carry the pass object")>
<cfset check(find('"genericClasses"', savePayload) GT 0, "Save token must carry the pass class")>
<cfset check(find('"https://example.com"', savePayload) GT 0, "Save token must keep the configured origin")>
<cfset saveVerifier = createObject("java", "java.security.Signature").getInstance("SHA256withRSA")>
<cfset saveVerifier.initVerify(pair.getPublic())>
<cfset saveVerifier.update(toString(listGetAt(saveToken, 1, ".") & "." & listGetAt(saveToken, 2, ".")).getBytes("UTF-8"))>
<cfset check(saveVerifier.verify(service.base64UrlDecode(listGetAt(saveToken, 3, "."))), "Save token signature did not verify")>

<cfset unsigned = service.generateApplePass(passDir)>
<cfset check(NOT (isBoolean(unsigned.get("success")) AND unsigned.get("success")), "Signing without certificates must fail")>
<cfset check(findNoCase("certificate", unsigned.get("errorMessage")) GT 0, unsigned.get("errorMessage"))>

<cfset openssl = "C:\Program Files\Git\mingw64\bin\openssl.exe">
<cfif fileExists(openssl)>
	<cfset certDir = getTempDirectory() & "wallet-cert-" & createUUID()>
	<cfset directoryCreate(certDir)>
	<cfset keyPath = certDir & "\key.pem">
	<cfset certPath = certDir & "\cert.pem">
	<cfset signer = new src.WalletPassService(
		opensslPath = openssl,
		wwdrCertPath = certPath,
		signerCertPath = certPath,
		signerKeyPath = keyPath,
		outputDirectory = certDir
	)>
	<cfset certArgs = createObject("java", "java.util.ArrayList").init()>
	<cfset certArgs.add(openssl)>
	<cfset certArgs.add("req")>
	<cfset certArgs.add("-x509")>
	<cfset certArgs.add("-newkey")>
	<cfset certArgs.add("rsa:2048")>
	<cfset certArgs.add("-keyout")>
	<cfset certArgs.add(keyPath)>
	<cfset certArgs.add("-out")>
	<cfset certArgs.add(certPath)>
	<cfset certArgs.add("-days")>
	<cfset certArgs.add("1")>
	<cfset certArgs.add("-nodes")>
	<cfset certArgs.add("-subj")>
	<cfset certArgs.add("/CN=WalletPassTest")>
	<cfset certProcess = createObject("java", "java.lang.ProcessBuilder").init(certArgs).start()>
	<cfset certFinished = certProcess.waitFor(60, createObject("java", "java.util.concurrent.TimeUnit").SECONDS)>
	<cfset check(certFinished AND certProcess.exitValue() EQ 0 AND fileExists(certPath), "Test certificate was not created")>
	<cfset signer.writePassDirectory(eventPass, certDir & "\sample", "")>
	<cfset packed = signer.generateApplePass(certDir & "\sample")>
	<cfset check(isBoolean(packed.get("success")) AND packed.get("success"), packed.get("errorMessage"))>
	<cfset packedFile = createObject("java", "java.io.File").init(toString(packed.get("passPath")))>
	<cfset check(packedFile.isFile() AND packedFile.length() GT 0, "pkpass file was empty")>
	<cfset magicStream = createObject("java", "java.io.FileInputStream").init(packedFile)>
	<cfset magicP = magicStream.read()>
	<cfset magicK = magicStream.read()>
	<cfset magicStream.close()>
	<cfset check(magicP EQ 80 AND magicK EQ 75, "pkpass must be a zip archive")>
	<cfset zipFile = createObject("java", "java.util.zip.ZipFile").init(packedFile)>
	<cfset check(NOT isNull(zipFile.getEntry("pass.json")), "pass.json must sit at the archive root")>
	<cfset check(NOT isNull(zipFile.getEntry("manifest.json")), "manifest.json must sit at the archive root")>
	<cfset check(NOT isNull(zipFile.getEntry("signature")), "signature must sit at the archive root")>
	<cfset zipFile.close()>
	<cfset directoryDelete(certDir, true)>
</cfif>

<cfset directoryDelete(passDir, true)>
<cfcontent type="text/plain; charset=utf-8" reset="true"><cfoutput>wallet_pass_service_test: PASS</cfoutput>
