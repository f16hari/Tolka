# Reporting a security or privacy problem

Use the repository’s **Security → Report a vulnerability** option if the host offers it. Otherwise contact the distributing maintainer privately through their published profile. Please avoid public exploit details or meeting content.

Include the app version, macOS version, steps to reproduce with synthetic input, what data could be affected, and whether the problem occurs in a clean source build. Never attach credentials, private transcripts, recordings, or real voice profiles.

Tolka processes system audio or microphone input only while captions are active. Mac audio includes unrelated playing apps. The optional copy action writes text to the general clipboard. The [data flow](docs/architecture.md) describes the scope and lifetime of the data. Treat unexpected network access during a session, undeclared recording, or capture that continues after stopping as a privacy issue.
