# Listas de programas usadas pelo Preparar para jogar (hub e scripts)

# Fechados a forca (nao guardam trabalho)
$AppsForcar = @('wallpaper32', 'wallpaper64', 'webwallpaper32', 'chrome', 'brave', 'msedge', 'firefox', 'opera', 'opera_gx',
                'OneDrive', 'slack', 'WhatsApp', 'WhatsApp.Root', 'ChatGPT', 'GeminiAppLauncher', 'Gemini',
                'ms-teams', 'Teams', 'PhoneExperienceHost', 'Widgets', 'DSATray',
                'IntelGraphicsSoftware', 'IntelGraphicsSoftware.Overlay')
# Fechados com educacao (se houver algo nao salvo, o programa pergunta)
$AppsGentis = @('Code', 'CapCut', 'Notion', 'WINWORD', 'EXCEL', 'POWERPNT')
# Launchers (Fortnite precisa da Epic, CS2 da Steam, VALORANT do Riot)
$AppsLaunchers = @('steam', 'steamwebhelper', 'EpicGamesLauncher', 'EpicWebHelper', 'RiotClientServices', 'RiotClientUx', 'RiotClientUxRender')
# Nunca fecha: Discord (call), Spotify (tem opcao propria), anti-cheat, audio, sistema

$NomesApps = @{
    'wallpaper32' = 'Wallpaper Engine'; 'wallpaper64' = 'Wallpaper Engine'; 'webwallpaper32' = 'Wallpaper Engine'
    'chrome' = 'Chrome'; 'brave' = 'Brave'; 'msedge' = 'Edge'; 'firefox' = 'Firefox'; 'opera' = 'Opera'; 'opera_gx' = 'Opera GX'
    'OneDrive' = 'OneDrive'; 'slack' = 'Slack'; 'WhatsApp' = 'WhatsApp'; 'WhatsApp.Root' = 'WhatsApp'; 'ChatGPT' = 'ChatGPT'
    'GeminiAppLauncher' = 'Gemini'; 'Gemini' = 'Gemini'; 'ms-teams' = 'Teams'; 'Teams' = 'Teams'
    'PhoneExperienceHost' = 'Vincular ao Celular'; 'Widgets' = 'Widgets'; 'DSATray' = 'Intel DSA'
    'IntelGraphicsSoftware' = 'Intel Graphics'; 'IntelGraphicsSoftware.Overlay' = 'Intel Graphics'
    'Code' = 'VS Code'; 'CapCut' = 'CapCut'; 'Notion' = 'Notion'; 'WINWORD' = 'Word'; 'EXCEL' = 'Excel'; 'POWERPNT' = 'PowerPoint'
    'steam' = 'Steam'; 'steamwebhelper' = 'Steam'; 'EpicGamesLauncher' = 'Epic'; 'EpicWebHelper' = 'Epic'
    'RiotClientServices' = 'Riot'; 'RiotClientUx' = 'Riot'; 'RiotClientUxRender' = 'Riot'
}
