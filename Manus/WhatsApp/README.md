# WhatsApp setup

Bot-Keep request mode is implemented in the Admin API and Integrations page.

- Base URL: `https://whatsapp-otp.bot-keep.xyz`
- Path: `/api/v1/send-otp`
- Header: `x-api-key`
- Body: `{ "number": "923495031007" }`

The supplied provider contract documents sending only. It does not document OTP verification or caller-supplied OTP codes. Keep Demo Mode enabled until the provider supplies a verification endpoint/contract and the remaining API key is configured.
