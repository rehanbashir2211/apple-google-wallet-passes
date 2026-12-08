<cfcomponent output="false">

	<cffunction name="init" access="public" returntype="any" output="false">
		<cfargument name="issuerId" type="string" required="false" default="">
		<cfargument name="serviceAccountJsonPath" type="string" required="false" default="">
		<cfargument name="opensslPath" type="string" required="false" default="openssl">
		<cfargument name="wwdrCertPath" type="string" required="false" default="">
		<cfargument name="signerCertPath" type="string" required="false" default="">
		<cfargument name="signerKeyPath" type="string" required="false" default="">
		<cfargument name="signerKeyPassword" type="string" required="false" default="">
		<cfargument name="outputDirectory" type="string" required="false" default="">
		<cfargument name="hexBackgroundColor" type="string" required="false" default="">

		<cfset variables.issuerId = trim(arguments.issuerId)>
		<cfset variables.serviceAccountJsonPath = trim(arguments.serviceAccountJsonPath)>
		<cfset variables.opensslPath = trim(arguments.opensslPath)>
		<cfif NOT len(variables.opensslPath)>
			<cfset variables.opensslPath = "openssl">
		</cfif>
		<cfset variables.wwdrCertPath = trim(arguments.wwdrCertPath)>
		<cfset variables.signerCertPath = trim(arguments.signerCertPath)>
		<cfset variables.signerKeyPath = trim(arguments.signerKeyPath)>
		<cfset variables.signerKeyPassword = arguments.signerKeyPassword>
		<cfset variables.googleClassEndpoint = "https://walletobjects.googleapis.com/walletobjects/v1/genericClass">
		<cfset variables.googleTokenEndpoint = "https://oauth2.googleapis.com/token">
		<cfset variables.hexBackgroundColor = trim(arguments.hexBackgroundColor)>
		<cfif NOT len(variables.hexBackgroundColor)>
			<cfset variables.hexBackgroundColor = "##1B3A4B">
		</cfif>

		<cfset var fallback = getDirectoryFromPath(getCurrentTemplatePath()) & "../passes">
		<cfset var chosen = trim(arguments.outputDirectory)>
		<cfif NOT len(chosen)>
			<cfset chosen = fallback>
		</cfif>
		<cfset variables.outputDirectory = createObject("java", "java.io.File").init(chosen).getCanonicalPath()>

		<cfreturn this>
	</cffunction>

	<cffunction name="buildEventTicket" access="public" returntype="any" output="false">
		<cfargument name="pass" type="any" required="true">

		<cfset var passTypeIdentifier = requireField(arguments.pass, "passTypeIdentifier")>
		<cfset var teamIdentifier = requireField(arguments.pass, "teamIdentifier")>
		<cfset var organizationName = requireField(arguments.pass, "organizationName")>
		<cfset var serialNumber = requireField(arguments.pass, "serialNumber")>
		<cfset var eventName = requireField(arguments.pass, "eventName")>
		<cfset var venue = requireField(arguments.pass, "venue")>
		<cfset var description = readField(arguments.pass, "description", eventName & " ticket")>
		<cfset var eventDate = readField(arguments.pass, "eventDate", "")>
		<cfset var holder = readField(arguments.pass, "holder", "Guest")>
		<cfset var barcodeMessage = readField(arguments.pass, "barcodeMessage", serialNumber)>
		<cfset var relevantDate = readField(arguments.pass, "relevantDate", "")>
		<cfset var latitude = readField(arguments.pass, "latitude", "")>
		<cfset var longitude = readField(arguments.pass, "longitude", "")>
		<cfset var relevantText = readField(arguments.pass, "relevantText", venue)>
		<cfset var webServiceURL = readField(arguments.pass, "webServiceURL", "")>
		<cfset var authenticationToken = readField(arguments.pass, "authenticationToken", "")>
		<cfset var ticket = m()>
		<cfset var eventTicket = m()>
		<cfset var primary = a()>
		<cfset var secondary = a()>
		<cfset var auxiliary = a()>
		<cfset var back = a()>
		<cfset var barcodes = a()>
		<cfset var locations = a()>
		<cfset var location = m()>

		<cfif (len(webServiceURL) AND NOT len(authenticationToken)) OR (NOT len(webServiceURL) AND len(authenticationToken))>
			<cfthrow type="WalletPass" message="webServiceURL and authenticationToken must be set together.">
		</cfif>
		<cfif len(authenticationToken) AND len(authenticationToken) LT 16>
			<cfthrow type="WalletPass" message="authenticationToken must be at least 16 characters.">
		</cfif>

		<cfset ticket.put("formatVersion", 1)>
		<cfset ticket.put("passTypeIdentifier", passTypeIdentifier)>
		<cfset ticket.put("serialNumber", serialNumber)>
		<cfset ticket.put("teamIdentifier", teamIdentifier)>
		<cfset ticket.put("organizationName", organizationName)>
		<cfset ticket.put("description", description)>
		<cfset ticket.put("foregroundColor", readField(arguments.pass, "foregroundColor", "rgb(255, 255, 255)"))>
		<cfset ticket.put("backgroundColor", readField(arguments.pass, "backgroundColor", "rgb(27, 58, 75)"))>
		<cfset ticket.put("labelColor", readField(arguments.pass, "labelColor", "rgb(255, 255, 255)"))>
		<cfif len(relevantDate)>
			<cfset ticket.put("relevantDate", relevantDate)>
		</cfif>
		<cfif len(webServiceURL)>
			<cfset ticket.put("webServiceURL", webServiceURL)>
			<cfset ticket.put("authenticationToken", authenticationToken)>
		</cfif>
		<cfif len(latitude) AND len(longitude)>
			<cfset location.put("latitude", latitude)>
			<cfset location.put("longitude", longitude)>
			<cfset location.put("relevantText", relevantText)>
			<cfset locations.add(location)>
			<cfset ticket.put("locations", locations)>
		</cfif>
		<cfset barcodes.add(barcode(barcodeMessage, readField(arguments.pass, "altText", barcodeMessage)))>
		<cfset ticket.put("barcodes", barcodes)>

		<cfset primary.add(field("event", "EVENT", eventName))>
		<cfset secondary.add(field("loc", "LOCATION", venue))>
		<cfif len(eventDate)>
			<cfset secondary.add(field("date", "DATE", eventDate))>
		</cfif>
		<cfset auxiliary.add(field("holder", "HOLDER", holder))>
		<cfset back.add(field("terms", "ENTRY", readField(arguments.pass, "terms", "Present this ticket at the door. The QR code admits one guest.")))>
		<cfset eventTicket.put("primaryFields", primary)>
		<cfset eventTicket.put("secondaryFields", secondary)>
		<cfset eventTicket.put("auxiliaryFields", auxiliary)>
		<cfset eventTicket.put("backFields", back)>
		<cfset ticket.put("eventTicket", eventTicket)>
		<cfreturn ticket>
	</cffunction>

	<cffunction name="buildGenericPass" access="public" returntype="any" output="false">
		<cfargument name="pass" type="any" required="true">

		<cfset var serialNumber = requireField(arguments.pass, "serialNumber")>
		<cfset var holderName = requireField(arguments.pass, "holderName")>
		<cfset var generic = m()>
		<cfset var header = a()>
		<cfset var primary = a()>
		<cfset var secondary = a()>
		<cfset var back = a()>
		<cfset var barcodes = a()>
		<cfset var passDoc = m()>
		<cfset var barcodeMessage = readField(arguments.pass, "barcodeMessage", serialNumber)>

		<cfset passDoc.put("formatVersion", 1)>
		<cfset passDoc.put("passTypeIdentifier", requireField(arguments.pass, "passTypeIdentifier"))>
		<cfset passDoc.put("serialNumber", serialNumber)>
		<cfset passDoc.put("teamIdentifier", requireField(arguments.pass, "teamIdentifier"))>
		<cfset passDoc.put("organizationName", requireField(arguments.pass, "organizationName"))>
		<cfset passDoc.put("description", readField(arguments.pass, "description", "Staff credential"))>
		<cfset passDoc.put("logoText", readField(arguments.pass, "logoText", "Staff credential"))>
		<cfset passDoc.put("foregroundColor", readField(arguments.pass, "foregroundColor", "rgb(255, 255, 255)"))>
		<cfset passDoc.put("backgroundColor", readField(arguments.pass, "backgroundColor", "rgb(60, 65, 76)"))>
		<cfset passDoc.put("labelColor", readField(arguments.pass, "labelColor", "rgb(255, 255, 255)"))>
		<cfset barcodes.add(barcode(barcodeMessage, readField(arguments.pass, "altText", barcodeMessage)))>
		<cfset passDoc.put("barcodes", barcodes)>
		<cfset header.add(field("staffNumber", readField(arguments.pass, "identifierLabel", "ID"), readField(arguments.pass, "identifierValue", serialNumber)))>
		<cfset primary.add(field("staffName", "NAME", holderName))>
		<cfset secondary.add(field("jobTitle", "ROLE", readField(arguments.pass, "role", "Staff")))>
		<cfif len(readField(arguments.pass, "expiry", ""))>
			<cfset secondary.add(field("expiryDate", "EXPIRES", readField(arguments.pass, "expiry", "")))>
		</cfif>
		<cfset back.add(field("note", "NOTE", readField(arguments.pass, "note", "This credential is valid only for the named holder.")))>
		<cfset generic.put("headerFields", header)>
		<cfset generic.put("primaryFields", primary)>
		<cfset generic.put("secondaryFields", secondary)>
		<cfset generic.put("backFields", back)>
		<cfset passDoc.put("generic", generic)>
		<cfreturn passDoc>
	</cffunction>

	<cffunction name="buildGoogleClass" access="public" returntype="any" output="false">
		<cfargument name="issuerId" type="string" required="true">
		<cfargument name="classSuffix" type="string" required="false" default="event-ticket">
		<cfargument name="issuerName" type="string" required="true">
		<cfargument name="hexBackgroundColor" type="string" required="false" default="">
		<cfargument name="logoUri" type="string" required="false" default="">

		<cfset var classDoc = m()>
		<cfset var logo = m()>
		<cfset var sourceUri = m()>
		<cfset var color = trim(arguments.hexBackgroundColor)>
		<cfif NOT len(color)>
			<cfset color = variables.hexBackgroundColor>
		</cfif>

		<cfif NOT len(trim(arguments.issuerId))>
			<cfthrow type="WalletPass" message="issuerId is required.">
		</cfif>
		<cfset classDoc.put("id", trim(arguments.issuerId) & "." & sanitizeId(arguments.classSuffix))>
		<cfset classDoc.put("issuerName", arguments.issuerName)>
		<cfset classDoc.put("reviewStatus", "UNDER_REVIEW")>
		<cfset classDoc.put("hexBackgroundColor", color)>
		<cfif len(trim(arguments.logoUri))>
			<cfset sourceUri.put("uri", trim(arguments.logoUri))>
			<cfset logo.put("sourceUri", sourceUri)>
			<cfset classDoc.put("logo", logo)>
		</cfif>
		<cfreturn classDoc>
	</cffunction>

	<cffunction name="buildGoogleEventObject" access="public" returntype="any" output="false">
		<cfargument name="issuerId" type="string" required="true">
		<cfargument name="classSuffix" type="string" required="false" default="event-ticket">
		<cfargument name="serialNumber" type="string" required="true">
		<cfargument name="organizationName" type="string" required="true">
		<cfargument name="eventName" type="string" required="true">
		<cfargument name="venue" type="string" required="true">
		<cfargument name="eventDate" type="string" required="false" default="">
		<cfargument name="holder" type="string" required="false" default="Guest">
		<cfargument name="hexBackgroundColor" type="string" required="false" default="">

		<cfset var objectDoc = m()>
		<cfset var modules = a()>
		<cfset var color = trim(arguments.hexBackgroundColor)>
		<cfif NOT len(color)>
			<cfset color = variables.hexBackgroundColor>
		</cfif>
		<cfset var classId = trim(arguments.issuerId) & "." & sanitizeId(arguments.classSuffix)>
		<cfset var objectId = trim(arguments.issuerId) & "." & sanitizeId(arguments.serialNumber)>

		<cfif NOT len(trim(arguments.issuerId))>
			<cfthrow type="WalletPass" message="issuerId is required.">
		</cfif>
		<cfset objectDoc.put("id", objectId)>
		<cfset objectDoc.put("classId", classId)>
		<cfset objectDoc.put("state", "ACTIVE")>
		<cfset objectDoc.put("hexBackgroundColor", color)>
		<cfset objectDoc.put("cardTitle", localized(arguments.organizationName))>
		<cfset objectDoc.put("header", localized(arguments.eventName))>
		<cfset objectDoc.put("subheader", localized(arguments.venue))>
		<cfset objectDoc.put("barcode", googleBarcode(arguments.serialNumber))>
		<cfif len(arguments.eventDate)>
			<cfset modules.add(textModule("date", "Date", arguments.eventDate))>
		</cfif>
		<cfset modules.add(textModule("venue", "Venue", arguments.venue))>
		<cfset modules.add(textModule("holder", "Holder", arguments.holder))>
		<cfset objectDoc.put("textModulesData", modules)>
		<cfreturn objectDoc>
	</cffunction>

	<cffunction name="writePassDirectory" access="public" returntype="string" output="false">
		<cfargument name="pass" type="any" required="true">
		<cfargument name="destination" type="string" required="true">
		<cfargument name="imageDirectory" type="string" required="false" default="">

		<cfset var destination = stripSlash(arguments.destination)>
		<cfset var images = []>
		<cfset var imagePath = "">
		<cfset var name = "">

		<cfif NOT directoryExists(destination)>
			<cfset directoryCreate(destination, true)>
		</cfif>
		<cfif len(arguments.imageDirectory) AND directoryExists(arguments.imageDirectory)>
			<cfset images = directoryList(arguments.imageDirectory, false, "path")>
			<cfloop array="#images#" index="imagePath">
				<cfif NOT fileExists(imagePath)>
					<cfcontinue>
				</cfif>
				<cfset name = getFileFromPath(imagePath)>
				<cfif listFindNoCase("pass.json,manifest.json,signature", name)>
					<cfcontinue>
				</cfif>
				<cfset fileCopy(imagePath, destination & "/" & name)>
			</cfloop>
		</cfif>
		<cfif fileExists(destination & "/manifest.json")>
			<cfset fileDelete(destination & "/manifest.json")>
		</cfif>
		<cfif fileExists(destination & "/signature")>
			<cfset fileDelete(destination & "/signature")>
		</cfif>
		<cfset writeUtf8(destination & "/pass.json", toJson(arguments.pass))>
		<cfreturn destination>
	</cffunction>

	<cffunction name="buildManifest" access="public" returntype="any" output="false">
		<cfargument name="passFolder" type="string" required="true">

		<cfset var manifest = m()>
		<cfset var files = directoryList(stripSlash(arguments.passFolder), false, "path")>
		<cfset var path = "">
		<cfset var name = "">

		<cfloop array="#files#" index="path">
			<cfif NOT fileExists(path)>
				<cfcontinue>
			</cfif>
			<cfset name = getFileFromPath(path)>
			<cfif listFindNoCase("manifest.json,signature,.DS_Store,Thumbs.db", name)>
				<cfcontinue>
			</cfif>
			<cfset manifest.put(name, sha1File(path))>
		</cfloop>
		<cfreturn manifest>
	</cffunction>

	<cffunction name="sha1File" access="public" returntype="string" output="false">
		<cfargument name="filepath" type="string" required="true">
		<cfreturn lcase(hash(fileReadBinary(arguments.filepath), "SHA-1"))>
	</cffunction>

	<cffunction name="generateApplePass" access="public" returntype="any" output="false">
		<cfargument name="passFolder" type="string" required="true">

		<cfset var result = resultStruct()>
		<cfset var folder = stripSlash(arguments.passFolder)>
		<cfset var manifest = "">
		<cfset var signed = "">
		<cfset var stamp = "">
		<cfset var pkpassPath = "">

		<cfif NOT directoryExists(folder) OR NOT fileExists(folder & "/pass.json")>
			<cfset result.put("errorMessage", "pass.json was not found in the pass directory.")>
			<cfreturn result>
		</cfif>

		<cfset manifest = buildManifest(folder)>
		<cfset writeUtf8(folder & "/manifest.json", toJson(manifest))>
		<cfset signed = signManifest(folder)>
		<cfif NOT isTrue(signed.get("success"))>
			<cfset result.put("errorMessage", toString(signed.get("errorMessage")))>
			<cfreturn result>
		</cfif>

		<cfif NOT directoryExists(variables.outputDirectory)>
			<cfset directoryCreate(variables.outputDirectory, true)>
		</cfif>
		<cfset stamp = dateFormat(now(), "yyyymmdd") & timeFormat(now(), "HHmmss")>
		<cfset pkpassPath = variables.outputDirectory & "/pass_" & stamp & ".pkpass">
		<cfif fileExists(pkpassPath)>
			<cfset fileDelete(pkpassPath)>
		</cfif>
		<cfset zipPassDirectory(folder, pkpassPath)>
		<cfif NOT fileExists(pkpassPath)>
			<cfset result.put("errorMessage", "The .pkpass archive was not created.")>
			<cfreturn result>
		</cfif>
		<cfset result.put("success", true)>
		<cfset result.put("errorMessage", "")>
		<cfset result.put("passPath", pkpassPath)>
		<cfreturn result>
	</cffunction>

	<cffunction name="downloadPkpass" access="public" returntype="void" output="false">
		<cfargument name="filepath" type="string" required="true">

		<cfset var requested = createObject("java", "java.io.File").init(arguments.filepath).getCanonicalFile()>
		<cfset var root = createObject("java", "java.io.File").init(variables.outputDirectory).getCanonicalFile()>
		<cfset var rootPath = root.getPath()>
		<cfset var requestedPath = requested.getPath()>
		<cfset var separator = createObject("java", "java.io.File").separator>

		<cfif right(rootPath, 1) NEQ separator>
			<cfset rootPath = rootPath & separator>
		</cfif>
		<cfif NOT requestedPath.toLowerCase().startsWith(rootPath.toLowerCase()) OR NOT requested.isFile() OR NOT requested.getName().endsWith(".pkpass")>
			<cfthrow type="WalletPass" message="Pass file is not available for download.">
		</cfif>
		<cfheader name="Content-Type" value="application/vnd.apple.pkpass">
		<cfheader name="Content-Disposition" value="attachment; filename=#requested.getName()#">
		<cfcontent file="#requestedPath#" reset="true">
	</cffunction>

	<cffunction name="createGoogleClass" access="public" returntype="any" output="false">
		<cfargument name="classBody" type="any" required="true">

		<cfset var result = resultStruct()>
		<cfset var account = "">
		<cfset var token = "">
		<cfset var httpResult = "">
		<cfset var status = 0>
		<cfset var interpreted = "">

		<cfif NOT len(variables.serviceAccountJsonPath) OR NOT fileExists(variables.serviceAccountJsonPath)>
			<cfset result.put("errorMessage", "Google service account JSON was not found.")>
			<cfreturn result>
		</cfif>
		<cfset account = readServiceAccount()>
		<cfset token = requestAccessToken(account)>
		<cfif NOT isTrue(token.get("success"))>
			<cfset result.put("errorMessage", toString(token.get("errorMessage")))>
			<cfreturn result>
		</cfif>

		<cfhttp url="#variables.googleClassEndpoint#" method="POST" timeout="30" result="httpResult" charset="utf-8">
			<cfhttpparam type="header" name="Authorization" value="Bearer #token.get('accessToken')#">
			<cfhttpparam type="header" name="Content-Type" value="application/json">
			<cfhttpparam type="body" value="#toJson(arguments.classBody)#">
		</cfhttp>

		<cfset status = val(httpResult.responseHeader.status_code)>
		<cfset interpreted = interpretGoogleClassResponse(status, toString(httpResult.fileContent))>
		<cfif NOT len(toString(interpreted.get("classId")))>
			<cfset interpreted.put("classId", readField(arguments.classBody, "id"))>
		</cfif>
		<cfreturn interpreted>
	</cffunction>

	<cffunction name="interpretGoogleClassResponse" access="public" returntype="any" output="false">
		<cfargument name="statusCode" type="numeric" required="true">
		<cfargument name="body" type="string" required="true">

		<cfset var result = resultStruct()>
		<cfset var status = int(arguments.statusCode)>
		<cfset var parsed = {}>
		<cfset var err = "">

		<cfif isJSON(arguments.body)>
			<cfset parsed = deserializeJSON(arguments.body)>
		</cfif>
		<cfif status EQ 200 OR status EQ 201 OR status EQ 409>
			<cfset result.put("success", true)>
			<cfset result.put("errorMessage", "")>
			<cfif isStruct(parsed) AND structKeyExists(parsed, "id")>
				<cfset result.put("classId", toString(parsed.id))>
			</cfif>
			<cfreturn result>
		</cfif>
		<cfset result.put("success", false)>
		<cfif isStruct(parsed) AND structKeyExists(parsed, "error")>
			<cfset err = parsed.error>
			<cfif isStruct(err) AND structKeyExists(err, "message")>
				<cfset result.put("errorMessage", toString(err.message))>
			<cfelseif isSimpleValue(err)>
				<cfset result.put("errorMessage", toString(err))>
			</cfif>
		</cfif>
		<cfreturn result>
	</cffunction>

	<cffunction name="issueGoogleSaveLink" access="public" returntype="any" output="false">
		<cfargument name="genericObject" type="any" required="true">
		<cfargument name="classBody" type="any" required="false" default="">
		<cfargument name="origins" type="any" required="false" default="">
		<cfargument name="issuedAt" type="numeric" required="false" default="0">

		<cfset var result = resultStruct()>
		<cfset var account = "">

		<cfif NOT len(variables.serviceAccountJsonPath) OR NOT fileExists(variables.serviceAccountJsonPath)>
			<cfset result.put("errorMessage", "Google service account JSON was not found.")>
			<cfreturn result>
		</cfif>
		<cfset account = readServiceAccount()>
		<cfreturn buildSaveToWalletUrl(account.private_key, account.client_email, arguments.genericObject, arguments.classBody, arguments.origins, arguments.issuedAt)>
	</cffunction>

	<cffunction name="buildSaveToWalletUrl" access="public" returntype="any" output="false">
		<cfargument name="privateKeyPem" type="string" required="true">
		<cfargument name="clientEmail" type="string" required="true">
		<cfargument name="genericObject" type="any" required="true">
		<cfargument name="classBody" type="any" required="false" default="">
		<cfargument name="origins" type="any" required="false" default="">
		<cfargument name="issuedAt" type="numeric" required="false" default="0">

		<cfset var result = resultStruct()>
		<cfset var issued = int(createObject("java", "java.lang.System").currentTimeMillis() / 1000)>
		<cfif arguments.issuedAt GT 0>
			<cfset issued = int(arguments.issuedAt)>
		</cfif>
		<cfset var header = m()>
		<cfset var payload = m()>
		<cfset var objects = a()>
		<cfset var classes = a()>
		<cfset var body = m()>
		<cfset var jwt = "">

		<cfset header.put("alg", "RS256")>
		<cfset header.put("typ", "JWT")>
		<cfset payload.put("iss", arguments.clientEmail)>
		<cfset payload.put("aud", "google")>
		<cfset payload.put("typ", "savetowallet")>
		<cfset payload.put("iat", issued)>
		<cfif isArray(arguments.origins) AND arrayLen(arguments.origins)>
			<cfset payload.put("origins", arguments.origins)>
		</cfif>
		<cfset objects.add(arguments.genericObject)>
		<cfset body.put("genericObjects", objects)>
		<cfif NOT isSimpleValue(arguments.classBody) AND len(readField(arguments.classBody, "id"))>
			<cfset classes.add(arguments.classBody)>
			<cfset body.put("genericClasses", classes)>
		</cfif>
		<cfset payload.put("payload", body)>
		<cfset jwt = buildJwt(header, payload, arguments.privateKeyPem)>
		<cfset result.put("success", true)>
		<cfset result.put("errorMessage", "")>
		<cfset result.put("passURL", "https://pay.google.com/gp/v/save/" & jwt)>
		<cfreturn result>
	</cffunction>

	<cffunction name="buildOAuthClaims" access="public" returntype="any" output="false">
		<cfargument name="clientEmail" type="string" required="true">
		<cfargument name="issuedAt" type="numeric" required="true">

		<cfset var claims = m()>
		<cfset var issued = int(arguments.issuedAt)>
		<cfset claims.put("iss", arguments.clientEmail)>
		<cfset claims.put("scope", "https://www.googleapis.com/auth/wallet_object.issuer")>
		<cfset claims.put("aud", "https://oauth2.googleapis.com/token")>
		<cfset claims.put("iat", issued)>
		<cfset claims.put("exp", issued + 3600)>
		<cfreturn claims>
	</cffunction>

	<cffunction name="buildJwt" access="public" returntype="string" output="false">
		<cfargument name="header" type="any" required="true">
		<cfargument name="payload" type="any" required="true">
		<cfargument name="privateKeyPem" type="string" required="true">

		<cfset var signingInput = base64UrlEncode(toJson(arguments.header)) & "." & base64UrlEncode(toJson(arguments.payload))>
		<cfreturn signingInput & "." & signRs256(arguments.privateKeyPem, signingInput)>
	</cffunction>

	<cffunction name="toJson" access="public" returntype="string" output="false">
		<cfargument name="data" type="any" required="true">
		<cfreturn valueToJson("", arguments.data)>
	</cffunction>

	<cffunction name="base64UrlEncode" access="public" returntype="string" output="false">
		<cfargument name="value" type="any" required="true">

		<cfset var encoder = createObject("java", "java.util.Base64").getEncoder()>
		<cfset var raw = "">
		<cfset var className = "">
		<cftry>
			<cfset className = arguments.value.getClass().getName()>
			<cfcatch>
				<cfset className = "">
			</cfcatch>
		</cftry>
		<cfif isBinary(arguments.value) OR className EQ "[B">
			<cfset raw = encoder.encodeToString(arguments.value)>
		<cfelse>
			<cfset raw = encoder.encodeToString(toString(arguments.value).getBytes("UTF-8"))>
		</cfif>
		<cfset raw = replace(raw, chr(10), "", "all")>
		<cfset raw = replace(raw, chr(13), "", "all")>
		<cfset raw = replace(raw, "+", "-", "all")>
		<cfset raw = replace(raw, "/", "_", "all")>
		<cfset raw = replace(raw, "=", "", "all")>
		<cfreturn raw>
	</cffunction>

	<cffunction name="base64UrlDecode" access="public" returntype="any" output="false">
		<cfargument name="value" type="string" required="true">

		<cfset var text = replace(replace(arguments.value, "-", "+", "all"), "_", "/", "all")>
		<cfset var remainder = len(text) MOD 4>
		<cfif remainder EQ 2>
			<cfset text &= "==">
		<cfelseif remainder EQ 3>
			<cfset text &= "=">
		</cfif>
		<cfreturn createObject("java", "java.util.Base64").getDecoder().decode(text)>
	</cffunction>

	<cffunction name="m" access="private" returntype="any" output="false">
		<cfreturn createObject("java", "java.util.LinkedHashMap").init()>
	</cffunction>

	<cffunction name="a" access="private" returntype="any" output="false">
		<cfreturn createObject("java", "java.util.ArrayList").init()>
	</cffunction>

	<cffunction name="field" access="private" returntype="any" output="false">
		<cfargument name="key" type="string" required="true">
		<cfargument name="label" type="string" required="true">
		<cfargument name="value" type="string" required="true">
		<cfset var item = m()>
		<cfset item.put("key", arguments.key)>
		<cfset item.put("label", arguments.label)>
		<cfset item.put("value", arguments.value)>
		<cfreturn item>
	</cffunction>

	<cffunction name="barcode" access="private" returntype="any" output="false">
		<cfargument name="message" type="string" required="true">
		<cfargument name="altText" type="string" required="true">
		<cfset var item = m()>
		<cfset item.put("message", arguments.message)>
		<cfset item.put("format", "PKBarcodeFormatQR")>
		<cfset item.put("messageEncoding", "iso-8859-1")>
		<cfset item.put("altText", arguments.altText)>
		<cfreturn item>
	</cffunction>

	<cffunction name="localized" access="private" returntype="any" output="false">
		<cfargument name="value" type="string" required="true">
		<cfset var wrapper = m()>
		<cfset var text = m()>
		<cfset text.put("language", "en-US")>
		<cfset text.put("value", arguments.value)>
		<cfset wrapper.put("defaultValue", text)>
		<cfreturn wrapper>
	</cffunction>

	<cffunction name="googleBarcode" access="private" returntype="any" output="false">
		<cfargument name="value" type="string" required="true">
		<cfset var item = m()>
		<cfset item.put("type", "QR_CODE")>
		<cfset item.put("value", arguments.value)>
		<cfset item.put("alternateText", arguments.value)>
		<cfreturn item>
	</cffunction>

	<cffunction name="textModule" access="private" returntype="any" output="false">
		<cfargument name="id" type="string" required="true">
		<cfargument name="header" type="string" required="true">
		<cfargument name="body" type="string" required="true">
		<cfset var item = m()>
		<cfset item.put("id", arguments.id)>
		<cfset item.put("header", arguments.header)>
		<cfset item.put("body", arguments.body)>
		<cfreturn item>
	</cffunction>

	<cffunction name="resultStruct" access="private" returntype="any" output="false">
		<cfset var result = m()>
		<cfset result.put("success", false)>
		<cfset result.put("passPath", "")>
		<cfset result.put("passURL", "")>
		<cfset result.put("classId", "")>
		<cfset result.put("errorMessage", "Try again!")>
		<cfreturn result>
	</cffunction>

	<cffunction name="readField" access="private" returntype="string" output="false">
		<cfargument name="source" type="any" required="true">
		<cfargument name="key" type="string" required="true">
		<cfargument name="defaultValue" type="string" required="false" default="">

		<cfset var value = "">
		<cfif isNull(arguments.source)>
			<cfreturn arguments.defaultValue>
		</cfif>
		<cfif isSimpleValue(arguments.source)>
			<cfreturn arguments.defaultValue>
		</cfif>
		<cftry>
			<cfif arguments.source.containsKey(arguments.key)>
				<cfset value = arguments.source.get(arguments.key)>
				<cfif isNull(value)>
					<cfreturn arguments.defaultValue>
				</cfif>
				<cfreturn toString(value)>
			</cfif>
			<cfcatch>
				<cfif isStruct(arguments.source) AND structKeyExists(arguments.source, arguments.key)>
					<cfreturn toString(arguments.source[arguments.key])>
				</cfif>
			</cfcatch>
		</cftry>
		<cfreturn arguments.defaultValue>
	</cffunction>

	<cffunction name="requireField" access="private" returntype="string" output="false">
		<cfargument name="source" type="any" required="true">
		<cfargument name="key" type="string" required="true">
		<cfset var value = trim(readField(arguments.source, arguments.key))>
		<cfif NOT len(value)>
			<cfthrow type="WalletPass" message="#arguments.key# is required.">
		</cfif>
		<cfreturn value>
	</cffunction>

	<cffunction name="sanitizeId" access="public" returntype="string" output="false">
		<cfargument name="value" type="string" required="true">
		<cfreturn reReplace(trim(arguments.value), "[^A-Za-z0-9._-]", "_", "all")>
	</cffunction>

	<cffunction name="valueToJson" access="private" returntype="string" output="false">
		<cfargument name="key" type="string" required="true">
		<cfargument name="value" type="any" required="true">

		<cfif isNull(arguments.value)>
			<cfreturn "null">
		</cfif>
		<cfif isInstanceOf(arguments.value, "java.lang.Boolean") OR (len(arguments.key) AND listFindNoCase("success,classSuccess,saveSuccess", arguments.key) AND isBoolean(arguments.value))>
			<cfif arguments.value>
				<cfreturn "true">
			</cfif>
			<cfreturn "false">
		</cfif>
		<cfif isInstanceOf(arguments.value, "java.lang.Number") AND listFindNoCase("formatVersion,latitude,longitude,iat,exp", arguments.key)>
			<cfreturn trim(toString(arguments.value))>
		</cfif>
		<cfif isSimpleValue(arguments.value)>
			<cfif listFindNoCase("formatVersion,latitude,longitude,iat,exp", arguments.key) AND isNumeric(arguments.value)>
				<cfreturn trim(toString(arguments.value))>
			</cfif>
			<cfif listFindNoCase("success,classSuccess,saveSuccess", arguments.key) AND isBoolean(arguments.value)>
				<cfif arguments.value>
				<cfreturn "true">
			</cfif>
			<cfreturn "false">
			</cfif>
			<cfreturn """" & jsonEscape(toString(arguments.value)) & """">
		</cfif>
		<cfif isStruct(arguments.value) OR isInstanceOf(arguments.value, "java.util.Map")>
			<cfreturn mapToJson(arguments.value)>
		</cfif>
		<cfif isArray(arguments.value) OR isInstanceOf(arguments.value, "java.util.List")>
			<cfreturn listToJson(arguments.value)>
		</cfif>
		<cfreturn """" & jsonEscape(toString(arguments.value)) & """">
	</cffunction>

	<cffunction name="mapToJson" access="private" returntype="string" output="false">
		<cfargument name="data" type="any" required="true">

		<cfset var parts = []>
		<cfset var keys = arguments.data.keySet().iterator()>
		<cfset var key = "">
		<cfset var value = "">
		<cfloop condition="keys.hasNext()">
			<cfset key = toString(keys.next())>
			<cfset value = arguments.data.get(key)>
			<cfset arrayAppend(parts, """" & jsonEscape(key) & """:" & valueToJson(key, value))>
		</cfloop>
		<cfreturn "{" & arrayToList(parts, ",") & "}">
	</cffunction>

	<cffunction name="listToJson" access="private" returntype="string" output="false">
		<cfargument name="data" type="any" required="true">

		<cfset var parts = []>
		<cfset var iterator = arguments.data.iterator()>
		<cfset var value = "">
		<cfloop condition="iterator.hasNext()">
			<cfset value = iterator.next()>
			<cfset arrayAppend(parts, valueToJson("", value))>
		</cfloop>
		<cfreturn "[" & arrayToList(parts, ",") & "]">
	</cffunction>

	<cffunction name="jsonEscape" access="private" returntype="string" output="false">
		<cfargument name="value" type="string" required="true">
		<cfset var text = arguments.value>
		<cfset text = replace(text, "\", "\\", "all")>
		<cfset text = replace(text, """", "\""", "all")>
		<cfset text = replace(text, chr(13) & chr(10), "\n", "all")>
		<cfset text = replace(text, chr(10), "\n", "all")>
		<cfset text = replace(text, chr(13), "\r", "all")>
		<cfset text = replace(text, chr(9), "\t", "all")>
		<cfset text = replace(text, chr(8), "\b", "all")>
		<cfset text = replace(text, chr(12), "\f", "all")>
		<cfreturn text>
	</cffunction>

	<cffunction name="signRs256" access="public" returntype="string" output="false">
		<cfargument name="privateKeyPem" type="string" required="true">
		<cfargument name="dataToSign" type="string" required="true">

		<cfset var privateKey = pemToPrivateKey(arguments.privateKeyPem)>
		<cfset var signature = createObject("java", "java.security.Signature").getInstance("SHA256withRSA")>
		<cfset signature.initSign(privateKey)>
		<cfset signature.update(toString(arguments.dataToSign).getBytes("UTF-8"))>
		<cfreturn base64UrlEncode(signature.sign())>
	</cffunction>

	<cffunction name="pemToPrivateKey" access="private" returntype="any" output="false">
		<cfargument name="privateKeyPem" type="string" required="true">

		<cfset var body = "">
		<cfset var keyBytes = "">
		<cfset var keySpec = "">
		<cfif NOT find("BEGIN PRIVATE KEY", arguments.privateKeyPem)>
			<cfthrow type="WalletPass" message="Google signing key must be a PKCS##8 private key.">
		</cfif>
		<cfset body = reReplace(arguments.privateKeyPem, "-----BEGIN PRIVATE KEY-----", "", "all")>
		<cfset body = reReplace(body, "-----END PRIVATE KEY-----", "", "all")>
		<cfset body = reReplace(body, "[[:space:]]", "", "all")>
		<cfset keyBytes = createObject("java", "java.util.Base64").getDecoder().decode(body)>
		<cfset keySpec = createObject("java", "java.security.spec.PKCS8EncodedKeySpec").init(keyBytes)>
		<cfreturn createObject("java", "java.security.KeyFactory").getInstance("RSA").generatePrivate(keySpec)>
	</cffunction>

	<cffunction name="signManifest" access="private" returntype="any" output="false">
		<cfargument name="passFolder" type="string" required="true">

		<cfset var result = resultStruct()>
		<cfset var args = createObject("java", "java.util.ArrayList").init()>
		<cfset var builder = "">
		<cfset var process = "">
		<cfset var finished = false>
		<cfset var output = "">
		<cfset var seconds = createObject("java", "java.util.concurrent.TimeUnit").SECONDS>

		<cfif NOT len(variables.wwdrCertPath) OR NOT fileExists(variables.wwdrCertPath)>
			<cfset result.put("errorMessage", "Apple WWDR certificate was not found.")>
			<cfreturn result>
		</cfif>
		<cfif NOT len(variables.signerCertPath) OR NOT fileExists(variables.signerCertPath)>
			<cfset result.put("errorMessage", "Apple signer certificate was not found.")>
			<cfreturn result>
		</cfif>
		<cfif NOT len(variables.signerKeyPath) OR NOT fileExists(variables.signerKeyPath)>
			<cfset result.put("errorMessage", "Apple signer private key was not found.")>
			<cfreturn result>
		</cfif>
		<cfif (find("\", variables.opensslPath) OR find("/", variables.opensslPath)) AND NOT fileExists(variables.opensslPath)>
			<cfset result.put("errorMessage", "OpenSSL was not found at the configured path.")>
			<cfreturn result>
		</cfif>
		<cfif fileExists(arguments.passFolder & "/signature")>
			<cfset fileDelete(arguments.passFolder & "/signature")>
		</cfif>

		<cfset args.add(variables.opensslPath)>
		<cfset args.add("smime")>
		<cfset args.add("-binary")>
		<cfset args.add("-sign")>
		<cfset args.add("-certfile")>
		<cfset args.add(variables.wwdrCertPath)>
		<cfset args.add("-signer")>
		<cfset args.add(variables.signerCertPath)>
		<cfset args.add("-inkey")>
		<cfset args.add(variables.signerKeyPath)>
		<cfset args.add("-in")>
		<cfset args.add(arguments.passFolder & "/manifest.json")>
		<cfset args.add("-out")>
		<cfset args.add(arguments.passFolder & "/signature")>
		<cfset args.add("-outform")>
		<cfset args.add("DER")>
		<cfif len(variables.signerKeyPassword)>
			<cfset args.add("-passin")>
			<cfset args.add("env:WALLET_PASS_KEY_PASSWORD")>
		</cfif>

		<cfset builder = createObject("java", "java.lang.ProcessBuilder").init(args)>
		<cfset builder.redirectErrorStream(true)>
		<cfif len(variables.signerKeyPassword)>
			<cfset builder.environment().put("WALLET_PASS_KEY_PASSWORD", variables.signerKeyPassword)>
		</cfif>
		<cfset process = builder.start()>
		<cfset finished = process.waitFor(60, seconds)>
		<cfset output = readProcessOutput(process)>
		<cfif NOT finished>
			<cfset process.destroyForcibly()>
			<cfset result.put("errorMessage", "OpenSSL timed out while signing the pass.")>
			<cfreturn result>
		</cfif>
		<cfif process.exitValue() NEQ 0 OR NOT fileExists(arguments.passFolder & "/signature")>
			<cfset result.put("errorMessage", "OpenSSL did not create the pass signature. " & left(output, 500))>
			<cfreturn result>
		</cfif>
		<cfset result.put("success", true)>
		<cfset result.put("errorMessage", "")>
		<cfreturn result>
	</cffunction>

	<cffunction name="readProcessOutput" access="private" returntype="string" output="false">
		<cfargument name="process" type="any" required="true">
		<cfset var scanner = createObject("java", "java.util.Scanner").init(arguments.process.getInputStream(), "UTF-8")>
		<cfset scanner.useDelimiter("\A")>
		<cfif scanner.hasNext()>
			<cfreturn scanner.next()>
		</cfif>
		<cfreturn "">
	</cffunction>

	<cffunction name="readServiceAccount" access="private" returntype="any" output="false">
		<cfset var data = deserializeJSON(fileRead(variables.serviceAccountJsonPath, "utf-8"))>
		<cfif NOT structKeyExists(data, "client_email") OR NOT structKeyExists(data, "private_key")>
			<cfthrow type="WalletPass" message="Service account JSON is missing client_email or private_key.">
		</cfif>
		<cfreturn data>
	</cffunction>

	<cffunction name="requestAccessToken" access="private" returntype="any" output="false">
		<cfargument name="account" type="any" required="true">

		<cfset var result = resultStruct()>
		<cfset var issuedAt = int(createObject("java", "java.lang.System").currentTimeMillis() / 1000)>
		<cfset var header = m()>
		<cfset var claims = "">
		<cfset var assertion = "">
		<cfset var httpResult = "">
		<cfset var parsed = {}>

		<cfset header.put("alg", "RS256")>
		<cfset header.put("typ", "JWT")>
		<cfset claims = buildOAuthClaims(arguments.account.client_email, issuedAt)>
		<cfset assertion = buildJwt(header, claims, arguments.account.private_key)>

		<cfhttp url="#variables.googleTokenEndpoint#" method="POST" timeout="30" result="httpResult" charset="utf-8">
			<cfhttpparam type="formfield" name="grant_type" value="urn:ietf:params:oauth:grant-type:jwt-bearer">
			<cfhttpparam type="formfield" name="assertion" value="#assertion#">
		</cfhttp>

		<cfif NOT isJSON(toString(httpResult.fileContent))>
			<cfset result.put("errorMessage", "Google token endpoint did not return JSON.")>
			<cfreturn result>
		</cfif>
		<cfset parsed = deserializeJSON(toString(httpResult.fileContent))>
		<cfif structKeyExists(parsed, "access_token") AND len(parsed.access_token)>
			<cfset result.put("success", true)>
			<cfset result.put("errorMessage", "")>
			<cfset result.put("accessToken", parsed.access_token)>
			<cfreturn result>
		</cfif>
		<cfif structKeyExists(parsed, "error_description")>
			<cfset result.put("errorMessage", toString(parsed.error_description))>
		<cfelseif structKeyExists(parsed, "error")>
			<cfset result.put("errorMessage", toString(parsed.error))>
		</cfif>
		<cfreturn result>
	</cffunction>

	<cffunction name="writeUtf8" access="private" returntype="void" output="false">
		<cfargument name="path" type="string" required="true">
		<cfargument name="content" type="string" required="true">
		<cfset var writer = createObject("java", "java.io.OutputStreamWriter").init(
			createObject("java", "java.io.FileOutputStream").init(arguments.path),
			"UTF-8"
		)>
		<cfset writer.write(arguments.content)>
		<cfset writer.close()>
	</cffunction>

	<cffunction name="zipPassDirectory" access="private" returntype="void" output="false">
		<cfargument name="folder" type="string" required="true">
		<cfargument name="archivePath" type="string" required="true">

		<cfset var zos = createObject("java", "java.util.zip.ZipOutputStream").init(createObject("java", "java.io.FileOutputStream").init(arguments.archivePath))>
		<cfset var files = directoryList(arguments.folder, false, "path")>
		<cfset var path = "">
		<cfset var name = "">
		<cfset var bytes = "">
		<cfset var entry = "">
		<cfset var crc = "">
		<cfset var size = 0>
		<cfset var stored = 0>

		<cfloop array="#files#" index="path">
			<cfif NOT fileExists(path)>
				<cfcontinue>
			</cfif>
			<cfset name = getFileFromPath(path)>
			<cfif listFindNoCase(".DS_Store,Thumbs.db", name)>
				<cfcontinue>
			</cfif>
			<cfset bytes = fileReadBinary(path)>
			<cfset size = arrayLen(bytes)>
			<cfset entry = createObject("java", "java.util.zip.ZipEntry").init(name)>
			<cfif listFindNoCase("manifest.json,signature", name)>
				<cfset crc = createObject("java", "java.util.zip.CRC32").init()>
				<cfset crc.update(bytes)>
				<cfset entry.setMethod(stored)>
				<cfset entry.setSize(size)>
				<cfset entry.setCompressedSize(size)>
				<cfset entry.setCrc(crc.getValue())>
			</cfif>
			<cfset zos.putNextEntry(entry)>
			<cfset zos.write(bytes, 0, size)>
			<cfset zos.closeEntry()>
		</cfloop>
		<cfset zos.close()>
	</cffunction>

	<cffunction name="stripSlash" access="private" returntype="string" output="false">
		<cfargument name="path" type="string" required="true">
		<cfset var text = trim(arguments.path)>
		<cfif right(text, 1) EQ "/" OR right(text, 1) EQ "\">
			<cfreturn left(text, len(text) - 1)>
		</cfif>
		<cfreturn text>
	</cffunction>

	<cffunction name="isTrue" access="private" returntype="boolean" output="false">
		<cfargument name="value" type="any" required="true">
		<cfreturn isBoolean(arguments.value) AND arguments.value>
	</cffunction>

</cfcomponent>
