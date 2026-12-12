# Koop testen (Beta B0/B1)

## Einmalig
- **Alle:** Tailscale installieren (tailscale.com, Konto kostenlos), im selben Tailnet anmelden. Der Host lädt die Freunde in sein Tailnet ein (Admin-Konsole → Users/Share). Danach sieht jeder die 100.x.y.z-Adresse des Hosts.
- **Host:** Godot 4.7, Ollama mit `qwen3.5:9b`, whisper-server und Pocket-TTS wie im Solo-Spiel (läuft alles bei dir).
- **Clients:** brauchen nur Godot und das Projekt (kein Ollama, kein Mikrofon-Server): ihre Sprache wird zum Host geschickt, die Stimme kommt von dort zurück.

## Starten
- Host: `powershell -File tools/start_host.ps1 -Name "Tom"`
- Client: `powershell -File tools/start_join.ps1 -HostAddress 100.x.y.z -Name "Anna"`
- Port 7777 (UDP). Im selben Netz geht auch die lokale IP statt Tailscale.

## Was geht
- Spieler sehen einander (Figur + Name), jeder führt eigene Gespräche (Taste E, Ctrl = sprechen); Gerüchte, Namen, Stimmung gelten je Spieler.
- Der Host hält die Welt. Wenn der Host das Spiel beendet, ist die Sitzung zu.

## Bekannte Grenzen
- Kein Speichern bei Clients, nur der Host speichert.
- Bewegung vertraut dem Client (Koop unter Freunden).
- Tailscale-Free: Nutzungsbedingungen (nicht-kommerziell) vor einem Verkauf prüfen.
