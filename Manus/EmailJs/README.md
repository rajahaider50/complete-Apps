# EmailJS setup

Connected services:

- SMTP: `service_s0rzl1u`
- Gmail: `service_822suop`

Templates:

- SMTP primary template: `template_ikwx20n`
- Gmail alternate template: `template_pb7ehva`

Both templates use these variables:

`to_email`, `to_name`, `subject`, `title`, `message`, `cta_text`, `cta_url`

EmailJS Account > Security is set to **Server-side**, which allows the Vercel API to authenticate with the private key. Private credentials are stored only as sensitive Vercel variables and are not committed.
