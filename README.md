# Vibe Obby

En hinderbana (obby) för Roblox, byggd för att fungera med handkontroll på PlayStation 5.
Spelet går även att spela på dator, mobil och Xbox.

## Vad som finns

- 12 banor med sex sorters hinder: hopp, lava, rörliga plattformar, plattformar som
  försvinner, smala balkar och snurrande lavabalkar.
- En checkpoint före varje bana. Dör man kommer man tillbaka till sin senaste checkpoint.
- Framsteg och antal vinster sparas mellan spelomgångar.
- Topplista med "Bana" och "Vinster".
- Knapp för att gå tillbaka till checkpoint: triangel på PlayStation, Y på Xbox, R på tangentbord.

Banan ritas inte för hand i Studio. Servern bygger den när spelet startar, utifrån listan
`Config.Stages` i `src/shared/Config.luau`. Ändra listan för att lägga till, ta bort eller
byta ordning på banor. All text som spelaren ser ligger i samma fil.

## Kom igång

Du behöver [Roblox Studio](https://create.roblox.com/) och [Rojo](https://rojo.space/) 7.

**Enklast: bygg en färdig place-fil**

```
rojo build -o build/VibeObby.rbxl
```

Öppna `build/VibeObby.rbxl` i Roblox Studio och tryck på Play.

**Om du vill ändra koden medan Studio är öppet**

1. Installera Rojo-pluginet i Roblox Studio.
2. Kör `rojo serve` i den här mappen.
3. Öppna en place i Studio, klicka på Rojo-pluginet och välj Connect.

Skripten tar bort mallens `Baseplate` och `SpawnLocation` när spelet startar, så det går
bra att börja från mallen "Baseplate".

## Publicera så att spelet går att spela på PS5

Roblox-spel installeras inte direkt på konsolen. Du publicerar spelet till Roblox och
slår på stöd för konsol. Sedan hittar man det i Roblox-appen på PlayStation.

1. I Studio: **File → Publish to Roblox**.
2. Slå på **Console** under spelbara enheter. I Studio ligger det under
   **File → Game Settings → Basic Info → Playable Devices**. Samma inställning finns på
   Creator Dashboard under spelets inställningar.
3. Fyll i frågeformuläret om innehåll och ålder på Creator Dashboard. Utan det visas inte
   spelet för alla spelare.
4. Gör spelet publikt.
5. Slå på **Enable Studio Access to API Services** under Game Settings → Security om du
   vill att framsteg ska sparas även när du testar i Studio.

Menyerna hos Roblox byter namn ibland. Stämmer inte stegen, sök efter "console" i
Roblox dokumentation för skapare.

## Testa med handkontroll innan du publicerar

- Koppla en DualSense eller annan handkontroll till datorn och tryck på Play i Studio.
- Studio har också en kontrollemulator och en enhetsemulator där du kan välja en TV-skärm.

## Se banan utan Roblox

`preview/index.html` är en 3D-förhandsvisning av banan som går att öppna i en webbläsare.
Den ritar samma delar som spelet bygger, med samma färger och samma tempo på hindren,
men utan Roblox ljus, figurer och fysik.

Efter en ändring av banan uppdaterar du förhandsvisningen med [Lune](https://lune-org.github.io/docs):

```
lune run preview/export.luau
```

Sidan läser `preview/course.json` och behöver därför öppnas via en webbserver,
till exempel `python3 -m http.server` i mappen `preview`.

## Filer

| Fil | Vad den gör |
| --- | --- |
| `src/shared/Config.luau` | Banlista, texter och inställningar |
| `src/server/ObbyBuilder.luau` | Bygger banan av Parts |
| `src/server/Main.server.luau` | Checkpoints, respawn, sparade framsteg, topplista |
| `src/client/Obstacles.client.luau` | Rör på hindren och dödar spelaren vid lava |
| `src/client/Hud.client.luau` | Text på skärmen och knappen "till checkpoint" |
| `preview/export.luau` | Kör banbyggaren utanför Roblox och skriver `preview/course.json` |
| `preview/index.html` | 3D-förhandsvisningen |
