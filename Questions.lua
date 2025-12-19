print("|cff00ff00[WT]|r >>> Questions.lua LOADED NOW <<<")

local function WT_Q_ERR(err)
    local msg = tostring(err)
    if debugstack then
        msg = msg .. "\n" .. debugstack(2, 10, 10)
    end
    print("|cffff0000[WT]|r Questions.lua ERROR:\n" .. msg)
end

local ok = xpcall(function()
    local WT = WowTrivia
    if not WT then
        print("|cffff0000[WT]|r ERREUR: WowTrivia est nil. Core.lua n'est pas initialisé ou l'ordre .toc est mauvais.")
        return
    end

    WT.Questions = WT.Questions or {}
    local Questions = WT.Questions

    -- =========================
    -- Utilitaires d'abord
    -- =========================
    local function SafeWipe(t)
        if not t then return end
        if wipe then
            wipe(t)
        else
            for k in pairs(t) do
                t[k] = nil
            end
        end
    end

    -- RNG local
    local Random = math.random
    local seeded = false

    local function EnsureSeeded()
        if seeded then return end
        seeded = true

        local server = (GetServerTime and GetServerTime()) or time()
        local frac = 0
        if GetTime then
            frac = math.floor((GetTime() * 1000000) % 1000000)
        end
        local seed = server + frac

        if type(math.randomseed) == "function" then
            math.randomseed(seed)
            math.random(); math.random(); math.random()
            Random = math.random
            return
        end

        -- fallback PRNG local
        local a, c, m = 1103515245, 12345, 2^31
        seed = seed % m
        Random = function(min, max)
            seed = (a * seed + c) % m
            local r = seed / m
            if min == nil then return r end
            if max == nil then max = min; min = 1 end
            return math.floor(r * (max - min + 1)) + min
        end
    end

    local function CloneQuestion(q)
        if not q then return nil end
        local copy = {}
        for k, v in pairs(q) do
            copy[k] = v
        end
        if q.answers then
            copy.answers = {}
            for i = 1, #q.answers do
                copy.answers[i] = q.answers[i]
            end
        end
        return copy
    end

    local function ShuffleAnswers(q)
        if not q or not q.answers or not q.correct then
            return
        end

        local correctIndex = tonumber(q.correct) or 1
        local answers = q.answers

        for i = #answers, 2, -1 do
            local j = Random(1, i)
            answers[i], answers[j] = answers[j], answers[i]

            if i == correctIndex then
                correctIndex = j
            elseif j == correctIndex then
                correctIndex = i
            end
        end

        q.correct = correctIndex
    end

    local Q = {{
        id = "lore_0001",
        question = "Quel est le nom du roi de Lordaeron, père d'Arthas ?",
        answers = {"Terenas Menethil II", "Varian Wrynn", "Magni Barbe-de-Bronze", "Genn Grisetête"},
        correct = 1,
        explanation = "Arthas est le fils de Terenas Menethil II."
    }, {
        id = "lore_0002",
        question = "Quelle capitale est associée aux Elfes de la Nuit (Kaldorei) ?",
        answers = {"Darnassus", "Lune-d’Argent", "Forgefer", "Orgrimmar"},
        correct = 1,
        explanation = "Darnassus était la capitale kaldorei."
    }, {
        id = "raid_0001",
        question = "Quel est le dernier boss du raid 'Cœur du Magma' (vanilla) ?",
        answers = {"Ragnaros", "Onyxia", "Nefarian", "C’Thun"},
        correct = 1,
        explanation = "Ragnaros est le boss final de MC."
    }, {
        id = "raid_0002",
        question = "Dans 'Wrath of the Lich King', quel raid abrite le Roi-Liche ?",
        answers = {"Citadelle de la Couronne de Glace", "Naxxramas", "Ulduar", "Le Sanctum Rubis"},
        correct = 1,
        explanation = "Arthas est affronté à ICC."
    }, {
        id = "zone_0001",
        question = "Quelle zone est connue comme la patrie des Taurens (capitale) ?",
        answers = {"Les Pitons-du-Tonnerre", "Orgrimmar", "Les Clairières de Tirisfal", "Lune-d’Argent"},
        correct = 1,
        explanation = "Thunder Bluff = capitale taurène."
    }, {
        id = "dungeon_0001",
        question = "Quel donjon classique est associé à la prison de Stormwind ?",
        answers = {"Les Mortemines", "Le Goulet des Chanteguerres", "Les Profondeurs de Rochenoire", "La Prison"},
        correct = 4,
        explanation = "Le donjon s'appelle 'La Prison'."
    }, {
        id = "class_0001",
        question = "Quelle ressource principale utilise le Voleur (classique) ?",
        answers = {"Rage", "Énergie", "Fureur runique", "Concentration"},
        correct = 2,
        explanation = "Le Voleur utilise l'Énergie."
    }, {
        id = "class_0002",
        question = "Quelle classe peut se transformer en formes animales (ours, félin, etc.) ?",
        answers = {"Druide", "Chaman", "Paladin", "Moine"},
        correct = 1,
        explanation = "Le Druide dispose de plusieurs formes."
    }, {
        id = "lore_0003",
        question = "Quel dragon est le gardien du Vol draconique noir (anciennement) ?",
        answers = {"Ysera", "Nozdormu", "Neltharion (Aile-de-Mort)", "Alexstrasza"},
        correct = 3,
        explanation = "Neltharion est l'Aspect du vol noir."
    }, {
        id = "raid_0003",
        question = "Quel raid de Burning Crusade se déroule dans la forteresse de Kael’thas (version raid) ?",
        answers = {"Le Donjon de la Tempête", "Karazhan", "Hyjal", "Temple Noir"},
        correct = 1,
        explanation = "Kael’thas est au Donjon de la Tempête (raid)."
    }, {
        id = "zone_0002",
        question = "Quelle zone est la capitale des Réprouvés (Forsaken) ?",
        answers = {"Fossoyeuse (Undercity)", "Orgrimmar", "Gadgetzan", "Tranquillien"},
        correct = 1,
        explanation = "Undercity = capitale des Réprouvés."
    }, {
        id = "lore_0004",
        question = "Quel personnage est connu comme 'le Prophète' chez les Draeneï ?",
        answers = {"Velen", "Maraad", "Akama", "Kil’jaeden"},
        correct = 1,
        explanation = "Velen dirige les Draeneï."
    }, {
        id = "raid_0004",
        question = "Quel est le dernier boss d'Ulduar (WotLK) ?",
        answers = {"Yogg-Saron", "Algalon l’Observateur", "Mimiron", "Le général Vezax"},
        correct = 1,
        explanation = "Yogg-Saron est le boss final principal d'Ulduar."
    }, {
        id = "dungeon_0002",
        question = "Où se situe 'Monastère Écarlate' ?",
        answers = {"Clairières de Tirisfal", "Bois de la Pénombre", "Les Carmines", "Les Serres-Rocheuses"},
        correct = 1,
        explanation = "Le Monastère Écarlate est à Tirisfal."
    }, {
        id = "class_0003",
        question = "Quelle classe utilise des totems (historique) ?",
        answers = {"Chaman", "Démoniste", "Prêtre", "Chasseur"},
        correct = 1,
        explanation = "Les totems sont iconiques du Chaman."
    }, {
        id = "lore_0005",
        question = "Quel est le nom de l'épée runique du Roi-Liche ?",
        answers = {"Frostmourne", "Ashbringer", "Gorehowl", "Doomhammer"},
        correct = 1,
        explanation = "Frostmourne est l'épée du Roi-Liche."
    }, {
        id = "raid_0005",
        question = "Quel boss est associé au raid 'Repaire d'Onyxia' ?",
        answers = {"Onyxia", "Nefarian", "Sartharion", "Malygos"},
        correct = 1,
        explanation = "Le raid est centré sur Onyxia."
    }, {
        id = "zone_0003",
        question = "Quelle ville est la capitale des Elfes de Sang ?",
        answers = {"Lune-d’Argent", "Darnassus", "Hurlevent", "Exodar"},
        correct = 1,
        explanation = "Silvermoon = capitale des Sin'dorei."
    }, {
        id = "dungeon_0003",
        question = "Les Profondeurs de Rochenoire sont situées sous quelle montagne ?",
        answers = {"Mont Rochenoire", "Hyjal", "La Couronne de Glace", "Le Trône des Marées"},
        correct = 1,
        explanation = "Tout le complexe est sous Blackrock Mountain."
    }, {
        id = "lore_0006",
        question = "Quelle organisation est dirigée par Tirion Fordring (WotLK) ?",
        answers = {"La Croisade d’Argent", "La Main d’Argent", "Le Marteau du Crépuscule", "La Lame d’Ébène"},
        correct = 1,
        explanation = "Tirion dirige la Croisade d’Argent."
    }, {
        id = "lore_0007",
        question = "Quel est le nom du chef de guerre orc qui a tué Mannoroth (WC3) ?",
        answers = {"Grommash Hurlenfer", "Thrall", "Orgrim Marteau-du-Destin", "Garrosh Hurlenfer"},
        correct = 1,
        explanation = "Grom tue Mannoroth, brisant la malédiction."
    }, {
        id = "lore_0008",
        question = "Quel archimage est le fondateur de Dalaran et des Kirin Tor (souvent associé à ce rôle) ?",
        answers = {"Antonidas", "Khadgar", "Jaina Portvaillant", "Kael’thas"},
        correct = 1,
        explanation = "Antonidas est une figure fondatrice majeure des Kirin Tor."
    }, {
        id = "lore_0009",
        question = "Quel est le nom du monde natal des Draeneï ?",
        answers = {"Argus", "Draenor", "Azeroth", "Outreterre"},
        correct = 1,
        explanation = "Les Draeneï viennent d'Argus."
    }, {
        id = "lore_0010",
        question = "Quel titan gardien est associé au panthéon et à la création des dragons (liens majeurs) ?",
        answers = {"Aman’Thul", "Sargeras", "Eonar", "Norgannon"},
        correct = 1,
        explanation = "Aman’Thul est le haut du Panthéon, lié aux Aspects via les Titans."
    }, {
        id = "lore_0011",
        question = "Qui est le premier Gardien (Guardian) de Tirisfal le plus connu, mentor de Khadgar ?",
        answers = {"Medivh", "Aegwynn", "Arugal", "Moroes"},
        correct = 1,
        explanation = "Medivh est le Gardien connu pour l'ouverture du Portail."
    }, {
        id = "lore_0012",
        question = "Quel est le nom de la Légion démoniaque menée par Sargeras ?",
        answers = {"La Légion ardente", "Le Marteau du Crépuscule", "Le Fléau", "Le Concordat argenté"},
        correct = 1,
        explanation = "Sargeras dirige la Légion ardente."
    }, {
        id = "lore_0013",
        question = "Quel est le nom du cheval du Roi-Liche (monture emblématique) ?",
        answers = {"Invincible", "Cauchemar", "Fougue-Argent", "Sang-de-Givre"},
        correct = 1,
        explanation = "Invincible est la monture d'Arthas."
    }, {
        id = "lore_0014",
        question = "Quel est le nom du siège de l'Alliance à Hurlevent (figure dirigeante) durant Vanilla ?",
        answers = {"Varian Wrynn", "Anduin Wrynn", "Bolvar Fordragon", "Uther"},
        correct = 3,
        explanation = "En Vanilla, Bolvar est la figure centrale à Stormwind (Varian absent)."
    }, {
        id = "lore_0015",
        question = "Quel peuple est aussi appelé 'les enfants des étoiles' ?",
        answers = {"Les Elfes de la Nuit", "Les Nains", "Les Taurens", "Les Trolls"},
        correct = 1,
        explanation = "Les Kaldorei sont liés à Elune et aux étoiles."
    }, {
        id = "lore_0016",
        question = "Quel est le nom du chef des Réprouvés pendant longtemps (avant changements ultérieurs) ?",
        answers = {"Sylvanas Coursevent", "Calia Menethil", "Nathanos", "Putress"},
        correct = 1,
        explanation = "Sylvanas est la Banshee Queen."
    }, {
        id = "lore_0017",
        question = "Quel est le nom de la capitale des Draeneï sur Azeroth (TBC) ?",
        answers = {"Exodar", "Shattrath", "Karabor", "Telmor"},
        correct = 1,
        explanation = "L'Exodar s'écrase sur Azuremyst."
    }, {
        id = "lore_0018",
        question = "Quel est le nom du chef tauren emblématique, fils de Cairne ?",
        answers = {"Baine Sabot-de-Sang", "Mayla Haut-Roc", "Hamuul Totem-Runique", "Eitrigg"},
        correct = 1,
        explanation = "Baine succède à Cairne."
    }, {
        id = "lore_0019",
        question = "Qui est l'Aspect du Vol vert ?",
        answers = {"Ysera", "Alexstrasza", "Nozdormu", "Malygos"},
        correct = 1,
        explanation = "Ysera veille sur le Rêve d’émeraude."
    }, {
        id = "lore_0020",
        question = "Qui est l'Aspect du Vol bleu (historique) ?",
        answers = {"Malygos", "Neltharion", "Ysera", "Kalecgos"},
        correct = 1,
        explanation = "Malygos fut l'Aspect du vol bleu."
    }, {
        id = "lore_0021",
        question = "Quel est le nom du royaume troll emblématique d'Azeroth lié à Zul'jin ?",
        answers = {"Amani", "Gurubashi", "Drakkari", "Farraki"},
        correct = 1,
        explanation = "Zul’jin est chef des Amani."
    }, {
        id = "lore_0022",
        question = "Quelle entité est vénérée par les Elfes de la Nuit ?",
        answers = {"Elune", "La Lumière", "Le Vide", "Les Loas"},
        correct = 1,
        explanation = "Elune est centrale dans la foi kaldorei."
    }, {
        id = "lore_0023",
        question = "Quel est le nom du continent principal de World of Warcraft côté Alliance/Horde (Vanilla) ?",
        answers = {"Kalimdor et les Royaumes de l'Est", "Norfendre et Pandarie", "Zandalar et Kul Tiras",
                   "Argus et Draenor"},
        correct = 1,
        explanation = "Vanilla se passe sur Kalimdor et les Royaumes de l'Est."
    }, {
        id = "lore_0024",
        question = "Quel est le nom de l'organisation de mages de Dalaran ?",
        answers = {"Kirin Tor", "Lame d'Ébène", "Hydre", "Croisade d’Argent"},
        correct = 1,
        explanation = "Les Kirin Tor gouvernent Dalaran."
    }, {
        id = "lore_0025",
        question = "Quel est le nom du grand arbre-monde lié à Darnassus ?",
        answers = {"Teldrassil", "Nordrassil", "Shaladrassil", "Vordrassil"},
        correct = 1,
        explanation = "Darnassus se trouvait sur Teldrassil."
    }, {
        id = "lore_0026",
        question = "Quel est le nom du puit d'énergie arcanique originel des Elfes (lié à l'Antique Kalimdor) ?",
        answers = {"Puits d’Éternité", "Puits de Soleil", "Puits des Ombres", "Puits de Vie"},
        correct = 1,
        explanation = "Le Puits d’Éternité est à l'origine."
    }, {
        id = "lore_0027",
        question = "Quel est le nom du puit d'énergie des Elfes de Sang ?",
        answers = {"Puits de Soleil", "Puits d’Éternité", "Puits de Lune", "Puits du Néant"},
        correct = 1,
        explanation = "Le Puits de Soleil alimente Quel’Thalas."
    }, {
        id = "lore_0028",
        question = "Quel est le nom du grand démon seigneur pitlord qui a corrompu les orcs ?",
        answers = {"Mannoroth", "Archimonde", "Kil’jaeden", "Magtheridon"},
        correct = 1,
        explanation = "Mannoroth est lié au sang démoniaque des orcs."
    }, {
        id = "lore_0029",
        question = "Quel est le nom du dragon Aspect du Vol rouge ?",
        answers = {"Alexstrasza", "Ysera", "Nozdormu", "Sindragosa"},
        correct = 1,
        explanation = "Alexstrasza = la Lieuse-de-Vie."
    }, {
        id = "lore_0030",
        question = "Quel est le nom de l'Aspect du Vol bronze ?",
        answers = {"Nozdormu", "Malygos", "Neltharion", "Alexstrasza"},
        correct = 1,
        explanation = "Nozdormu est lié au temps."
    }, {
        id = "lore_0031",
        question = "Quel est le nom de l'organisation paladine originelle d'Alliance (Warcraft) ?",
        answers = {"La Main d’Argent", "La Croisade d’Argent", "Les Gardiens de Tirisfal", "Les Kirin Tor"},
        correct = 1,
        explanation = "La Main d’Argent est l'ordre paladin historique."
    }, {
        id = "lore_0032",
        question = "Quel est le nom du chef orc qui a fondé la Horde moderne (Warcraft III) ?",
        answers = {"Thrall", "Garrosh", "Durotan", "Gul’dan"},
        correct = 1,
        explanation = "Thrall (Go'el) refonde la Horde."
    }, {
        id = "lore_0033",
        question = "Quel est le nom du démon eredar qui a mené la trahison des eredar sur Argus ?",
        answers = {"Kil’jaeden", "Illidan", "Sargeras", "Kazzak"},
        correct = 1,
        explanation = "Kil’jaeden est un des meneurs eredar de la Légion."
    }, {
        id = "lore_0034",
        question = "Quel est le nom du chef de la Lame d’Ébène (DK) à WotLK ?",
        answers = {"Darion Mograine", "Thassarian", "Koltira", "Bolvar Fordragon"},
        correct = 1,
        explanation = "Darion commande la Lame d’Ébène."
    }, {
        id = "lore_0035",
        question = "Quel est le nom de la ville neutre majeure de l’Outreterre (TBC) ?",
        answers = {"Shattrath", "Gadgetzan", "Dalaran", "Baie-du-Butin"},
        correct = 1,
        explanation = "Shattrath est la grande ville neutre de TBC."
    }, {
        id = "lore_0036",
        question = "Quel est le nom du fils de Deathwing devenu Aspect par la suite (lié au vol noir) ?",
        answers = {"Wrathion", "Nefarian", "Onyxia", "Sinestra"},
        correct = 1,
        explanation = "Wrathion est un acteur majeur post-Cataclysm."
    }, {
        id = "lore_0037",
        question = "Quel est le nom de l'archevêque de la Lumière à Stormwind (figure emblématique) ?",
        answers = {"Alonsus Faol", "Benedictus", "Uther", "Turalyon"},
        correct = 2,
        explanation = "Benedictus est l'archevêque connu à WoW (avant événements)."
    }, {
        id = "lore_0038",
        question = "Quel est le nom du chef worgen de Gilneas ?",
        answers = {"Genn Grisetête", "Darius Crowley", "Liam Grisetête", "Arugal"},
        correct = 1,
        explanation = "Genn Greymane dirige Gilneas."
    }, {
        id = "lore_0039",
        question = "Quel est le nom du chef nain de Forgefer (titre de roi) dans l'imaginaire classique ?",
        answers = {"Magni Barbe-de-Bronze", "Muradin Barbe-de-Bronze", "Brann Barbe-de-Bronze", "Moira Thaurissan"},
        correct = 1,
        explanation = "Magni est le roi nain emblématique."
    }, {
        id = "lore_0040",
        question = "Quel peuple est lié aux Loas (divinités sauvages) ?",
        answers = {"Les Trolls", "Les Draeneï", "Les Nains", "Les Gnomes"},
        correct = 1,
        explanation = "Les Loas sont centraux chez les trolls."
    }, {
        id = "lore_0041",
        question = "Quel est le nom du seigneur démon responsable de l'attaque de Hurlevent dans 'La Marche des Orcs' (figure) ?",
        answers = {"Blackhand", "Gul’dan", "Orgrim", "Cho’gall"},
        correct = 1,
        explanation = "Blackhand est un chef de guerre majeur de la Première Horde."
    }, {
        id = "lore_0042",
        question = "Quel est le nom de la cité humaine en ruines devenue zone de raid à Cataclysm (lien à Cho’gall) ?",
        answers = {"Grim Batol", "Stratholme", "Lordaeron", "Theramore"},
        correct = 1,
        explanation = "Grim Batol est fortement liée aux Twilight’s Hammer."
    }, {
        id = "lore_0043",
        question = "Quel est le nom du Prince déchu lié aux nathrezim et à la chute d’Arthas ?",
        answers = {"Mal’Ganis", "Mephistroth", "Tichondrius", "Varimathras"},
        correct = 1,
        explanation = "Mal’Ganis manipule Arthas à Stratholme."
    }, {
        id = "lore_0044",
        question = "Quel est le nom du père d’Anduin Wrynn ?",
        answers = {"Varian Wrynn", "Llane Wrynn", "Turalyon", "Bolvar Fordragon"},
        correct = 1,
        explanation = "Anduin est le fils de Varian."
    }, {
        id = "lore_0045",
        question = "Quel est le nom de la capitale humaine de Lordaeron avant la chute ?",
        answers = {"Lordaeron (Cité de Lordaeron)", "Hurlevent", "Theramore", "Dalaran"},
        correct = 1,
        explanation = "La Cité de Lordaeron tombe lors de la peste."
    }, {
        id = "lore_0046",
        question = "Quel est le nom de l'ancienne capitale orc de Durotar ?",
        answers = {"Orgrimmar", "Grommashar", "Nagrand", "Warsong Hold"},
        correct = 1,
        explanation = "Orgrimmar est la capitale de la Horde à Kalimdor."
    }, {
        id = "zone_0004",
        question = "Quelle zone contient la ville neutre de Baie-du-Butin ?",
        answers = {"Vallée de Strangleronce", "Désolace", "Tanaris", "Les Paluns"},
        correct = 1,
        explanation = "Booty Bay est en Strangleronce."
    }, {
        id = "zone_0005",
        question = "Dans quelle zone se trouve Gadgetzan ?",
        answers = {"Tanaris", "Féralas", "Les Tarides", "Silithus"},
        correct = 1,
        explanation = "Gadgetzan est à Tanaris."
    }, {
        id = "zone_0006",
        question = "Où se trouve la Porte des Ténèbres sur Azeroth ?",
        answers = {"Terres Foudroyées", "Steppes Ardentes", "Marais des Chagrins", "Tarides du Nord"},
        correct = 1,
        explanation = "Le Dark Portal est dans les Terres Foudroyées."
    }, {
        id = "zone_0007",
        question = "Quelle zone est connue pour l'Arbre-Monde Nordrassil ?",
        answers = {"Mont Hyjal", "Teldrassil", "Féralas", "Sombrivage"},
        correct = 1,
        explanation = "Nordrassil est à Hyjal."
    }, {
        id = "zone_0008",
        question = "Dans quelle zone se trouve la capitale naine Forgefer ?",
        answers = {"Dun Morogh", "Loch Modan", "Les Hinterlands", "Arathi"},
        correct = 1,
        explanation = "Ironforge est dans Dun Morogh."
    }, {
        id = "zone_0009",
        question = "Dans quelle zone se trouve le tram des profondeurs (Stormwind–Ironforge) côté nain ?",
        answers = {"Dun Morogh", "Les Carmines", "Forêt d’Elwynn", "Dalaran"},
        correct = 1,
        explanation = "L'entrée nain est à Ironforge (Dun Morogh)."
    }, {
        id = "zone_0010",
        question = "Quel désert contient la zone d'Uldum (Cataclysm) ?",
        answers = {"Uldum", "Tanaris", "Silithus", "Vol'dun"},
        correct = 1,
        explanation = "Uldum est sa propre zone désertique."
    }, {
        id = "zone_0011",
        question = "Quel marécage contient le donjon 'Temple englouti' (Atal'Hakkar) ?",
        answers = {"Marais des Chagrins", "Les Paluns", "Marche de l’Ouest", "Sombrivage"},
        correct = 1,
        explanation = "Sunken Temple est dans le Marais des Chagrins."
    }, {
        id = "zone_0012",
        question = "Quelle zone contient le Cratère d’Un’Goro ?",
        answers = {"Kalimdor", "Royaumes de l'Est", "Norfendre", "Pandarie"},
        correct = 1,
        explanation = "Un’Goro est à Kalimdor."
    }, {
        id = "zone_0013",
        question = "Quelle zone est associée au siège des nains sombrefer (Blackrock) ?",
        answers = {"Gorge des Vents brûlants", "Forêt de Sombrelune", "Hautes-terres d’Arathi", "Val de l’Est"},
        correct = 1,
        explanation = "Searing Gorge est proche du cœur sombrefer/Blackrock."
    }, {
        id = "zone_0014",
        question = "Quelle zone est le point de départ classique des humains (Vanilla) ?",
        answers = {"Forêt d’Elwynn", "Les Carmines", "Marche de l’Ouest", "Bois de la Pénombre"},
        correct = 1,
        explanation = "Elwynn = zone de départ humaine."
    }, {
        id = "zone_0015",
        question = "Quelle zone est le point de départ classique des orcs et trolls ?",
        answers = {"Durotar", "Les Tarides", "Mulgore", "Azshara"},
        correct = 1,
        explanation = "Durotar = départ orc/troll."
    }, {
        id = "zone_0016",
        question = "Quelle zone est le point de départ classique des taurens ?",
        answers = {"Mulgore", "Durotar", "Les Tarides", "Féralas"},
        correct = 1,
        explanation = "Mulgore = départ tauren."
    }, {
        id = "zone_0017",
        question = "Quelle zone est le point de départ classique des elfes de la nuit ?",
        answers = {"Teldrassil", "Sombrivage", "Féralas", "Azshara"},
        correct = 1,
        explanation = "Départ kaldorei : Teldrassil."
    }, {
        id = "zone_0018",
        question = "Quelle zone contient la ville de Tranquillien ?",
        answers = {"Terres Fantômes", "Bois des Chants éternels", "Maleterres de l’Ouest", "Hautes-terres Arathies"},
        correct = 1,
        explanation = "Tranquillien est dans les Terres Fantômes."
    }, {
        id = "zone_0019",
        question = "Quelle zone de Norfendre contient Dalaran (WotLK) ?",
        answers = {"Les Cieux de Cristal (au-dessus) / Norfendre", "Fjord Hurlant", "Toundra Boréenne",
                   "Désolation des dragons"},
        correct = 1,
        explanation = "Dalaran flotte au-dessus de Norfendre."
    }, {
        id = "zone_0020",
        question = "Quelle zone de Norfendre abrite le Tournoi d'Argent ?",
        answers = {"La Couronne de Glace", "Les Grisonnes", "Zul'Drak", "La Désolation des dragons"},
        correct = 1,
        explanation = "L'enceinte est en Couronne de Glace."
    }, {
        id = "zone_0021",
        question = "Dans quelle zone se trouve la capitale des Réprouvés 'Fossoyeuse' (entrée) ?",
        answers = {"Clairières de Tirisfal", "Maleterres de l’Ouest", "Forêt des Pins-Argentés",
                   "Hautes-terres d’Arathi"},
        correct = 1,
        explanation = "L'entrée d'Undercity est à Tirisfal."
    }, {
        id = "zone_0022",
        question = "Quel est le nom de la zone désertique connue pour les silithides et l'effort de guerre Ahn'Qiraj ?",
        answers = {"Silithus", "Tanaris", "Uldum", "Désolace"},
        correct = 1,
        explanation = "Silithus est liée à Ahn'Qiraj."
    }, {
        id = "zone_0023",
        question = "Quelle zone contient le Repaire d’Onyxia (entrée) ?",
        answers = {"Marécage d’Âprefange", "Les Paluns", "Terres Ingrates", "Steppes Ardentes"},
        correct = 1,
        explanation = "Onyxia est à Dustwallow Marsh."
    }, {
        id = "zone_0024",
        question = "Dans quelle zone se trouve Karazhan (entrée) ?",
        answers = {"Défilé de Deuillevent", "Bois de la Pénombre", "Les Carmines", "Marais des Chagrins"},
        correct = 1,
        explanation = "Karazhan est à Deadwind Pass."
    }, {
        id = "zone_0025",
        question = "Quelle zone contient Zul’Gurub (version classique) ?",
        answers = {"Vallée de Strangleronce", "Tanaris", "Silithus", "Féralas"},
        correct = 1,
        explanation = "ZG est en Strangleronce."
    }, {
        id = "zone_0026",
        question = "Quelle zone est célèbre pour la ville pirate de Baie-du-Butin et le Cap Strangleronce ?",
        answers = {"Strangleronce", "Bois des Chants éternels", "Dun Morogh", "Désolation des dragons"},
        correct = 1,
        explanation = "C'est la Strangleronce."
    }, {
        id = "zone_0027",
        question = "Quel est le nom de la zone du départ draeneï (TBC) ?",
        answers = {"Île de Brume-azur", "Péninsule des Flammes infernales", "Nagrand", "Terokkar"},
        correct = 1,
        explanation = "Azuremyst Isle = départ draeneï."
    }, {
        id = "zone_0028",
        question = "Quel est le nom de la zone du départ elfe de sang (TBC) ?",
        answers = {"Bois des Chants éternels", "Terres Fantômes", "Quel’Danas", "Les Hinterlands"},
        correct = 1,
        explanation = "Eversong Woods = départ BE."
    }, {
        id = "zone_0029",
        question = "Quel massif volcanique relie plusieurs donjons/raids (BRD, BRM, BWL…) ?",
        answers = {"Mont Rochenoire", "Mont Hyjal", "Pic Foudroyé", "Mont Givré"},
        correct = 1,
        explanation = "Blackrock Mountain est le hub."
    }, {
        id = "zone_0030",
        question = "Quelle zone est associée à la ville d’Orneval (Ashenvale) ?",
        answers = {"Orneval", "Féralas", "Azshara", "Sombrivage"},
        correct = 1,
        explanation = "Ashenvale = Orneval."
    }, {
        id = "zone_0031",
        question = "Quelle zone contient la cité gobeline de Kezan (point majeur) ?",
        answers = {"Kezan", "Azshara", "Tanaris", "Durotar"},
        correct = 1,
        explanation = "Kezan est la zone gobeline d'origine."
    }, {
        id = "zone_0032",
        question = "Quelle zone contient la capitale des worgens (Gilneas) ?",
        answers = {"Gilneas", "Hautes-terres du Crépuscule", "Hautes-terres d’Arathi", "Dalaran"},
        correct = 1,
        explanation = "Gilneas est une zone/royaume distinct."
    }, {
        id = "zone_0033",
        question = "Dans quelle zone se trouve la Désolation des dragons (WotLK) ?",
        answers = {"Norfendre", "Kalimdor", "Royaumes de l'Est", "Pandarie"},
        correct = 1,
        explanation = "Dragonblight est en Norfendre."
    }, {
        id = "dungeon_0004",
        question = "Quel donjon classique est situé dans la Marche de l’Ouest et lié aux Défias ?",
        answers = {"Les Mortemines", "Gnomeregan", "Uldaman", "Scholomance"},
        correct = 1,
        explanation = "Deadmines = donjon Défias."
    }, {
        id = "dungeon_0005",
        question = "Quel donjon classique se situe sous Forgefer (zone de départ) ?",
        answers = {"Gnomeregan", "La Prison", "Zul’Farrak", "Stratholme"},
        correct = 1,
        explanation = "Gnomeregan est proche de Dun Morogh."
    }, {
        id = "dungeon_0006",
        question = "Quel donjon classique est une forteresse nécromantique dans les Maleterres de l’Ouest ?",
        answers = {"Scholomance", "Uldaman", "Maraudon", "RFK"},
        correct = 1,
        explanation = "Scholomance est à proximité de Caer Darrow."
    }, {
        id = "dungeon_0007",
        question = "Quel donjon classique est divisé en plusieurs ailes et situé à Stratholme ?",
        answers = {"Stratholme", "Zul’Farrak", "BRD", "Hache-Tripes"},
        correct = 1,
        explanation = "Stratholme a des sections vivant/mort."
    }, {
        id = "dungeon_0008",
        question = "Quel donjon classique est une cité trogg/titan en Khaz Modan ?",
        answers = {"Uldaman", "Ulduar", "Ahn’Qiraj", "Ragefeu"},
        correct = 1,
        explanation = "Uldaman est en Khaz Modan (Badlands)."
    }, {
        id = "dungeon_0009",
        question = "Quel donjon classique est situé dans les Tarides du Nord et lié aux quilboars ?",
        answers = {"Kraal de Tranchebauge", "Cavernes des Lamentations", "Ragefeu", "Profondeurs de Rochenoire"},
        correct = 1,
        explanation = "Razorfen Kraul = RFK."
    }, {
        id = "dungeon_0010",
        question = "Quel donjon classique est situé dans les Tarides du Sud et lié aux quilboars (version plus haute) ?",
        answers = {"Souilles de Tranchebauge", "Kraal de Tranchebauge", "Maraudon", "Zul’Farrak"},
        correct = 1,
        explanation = "Razorfen Downs = RFD."
    }, {
        id = "dungeon_0011",
        question = "Quel donjon classique se situe sous Orgrimmar (entrée) ?",
        answers = {"Gouffre de Ragefeu", "Les Mortemines", "La Prison", "Hache-Tripes"},
        correct = 1,
        explanation = "Ragefire Chasm est à Orgrimmar."
    }, {
        id = "dungeon_0012",
        question = "Quel donjon classique est un labyrinthe dans Désolace (lié aux centaures) ?",
        answers = {"Maraudon", "Zul’Farrak", "BRD", "Gnomeregan"},
        correct = 1,
        explanation = "Maraudon est dans Désolace."
    }, {
        id = "dungeon_0013",
        question = "Quel donjon classique est un complexe ogre/elfe à Féralas ?",
        answers = {"Hache-Tripes", "Scholomance", "Stratholme", "Uldaman"},
        correct = 1,
        explanation = "Dire Maul = Hache-Tripes."
    }, {
        id = "dungeon_0014",
        question = "Quel donjon classique est un temple troll englouti dédié à Hakkar ?",
        answers = {"Temple englouti (Atal’Hakkar)", "Zul’Farrak", "Zul’Gurub", "Zul’Aman"},
        correct = 1,
        explanation = "Sunken Temple = Atal’Hakkar."
    }, {
        id = "dungeon_0015",
        question = "Quel donjon TBC est situé à Auchindoun (Terokkar) ?",
        answers = {"Cryptes Auchenaï", "La Fournaise du sang", "Les Salles de Sethekk", "Le Méchanar"},
        correct = 1,
        explanation = "Auchindoun contient plusieurs instances dont les Cryptes."
    }, {
        id = "dungeon_0016",
        question = "Quel donjon TBC se situe à Shattrath (près) via Auchindoun et met en scène les arakkoa ?",
        answers = {"Salles de Sethekk", "Les Tombes-mana", "Le Botanica", "Remparts des Flammes infernales"},
        correct = 1,
        explanation = "Sethekk = arakkoa."
    }, {
        id = "dungeon_0017",
        question = "Quel donjon TBC se situe à la Tempête et met en scène des éthériens (version héroïque connue) ?",
        answers = {"Les Tombes-mana", "Karazhan", "La Fournaise du sang", "L’Arcatraz"},
        correct = 1,
        explanation = "Mana-Tombs est lié aux éthériens."
    }, {
        id = "dungeon_0018",
        question = "Quel donjon TBC est dans la Péninsule des Flammes infernales et sert d'entrée au 'pack' ?",
        answers = {"Remparts des Flammes infernales", "Le Méchanar", "Salles Brisées", "Le Noir Marécage"},
        correct = 1,
        explanation = "Hellfire Ramparts est l'entrée du trio."
    }, {
        id = "dungeon_0019",
        question = "Quel donjon TBC est lié à Kael’thas et se situe dans Donjon de la Tempête (5 joueurs) ?",
        answers = {"Le Méchanar", "Les Cryptes Auchenaï", "Le Noir Marécage", "Le Bastion des Flammes infernales"},
        correct = 1,
        explanation = "Le Méchanar fait partie de Tempest Keep (5)."
    }, {
        id = "dungeon_0020",
        question = "Quel donjon WotLK est un fort vrykul dans le Fjord Hurlant ?",
        answers = {"Donjon d’Utgarde", "Le Nexus", "Azjol-Nérub", "Salles de Pierre"},
        correct = 1,
        explanation = "Utgarde Keep est en Howling Fjord."
    }, {
        id = "dungeon_0021",
        question = "Quel donjon WotLK est une instance liée aux dragons bleus dans la Toundra Boréenne ?",
        answers = {"Le Nexus", "Azjol-Nérub", "Drak’Tharon", "Salles de Reflet"},
        correct = 1,
        explanation = "Le Nexus est lié à Malygos."
    }, {
        id = "dungeon_0022",
        question = "Quel donjon WotLK est un royaume nerubien sous terre (lié à Anub'arak) ?",
        answers = {"Azjol-Nérub", "Le Nexus", "Salles de Foudre", "Le Fosse de Saron"},
        correct = 1,
        explanation = "Azjol-Nérub = nerubiens."
    }, {
        id = "dungeon_0023",
        question = "Quel donjon WotLK est un complexe titan dans les Pics Foudroyés ?",
        answers = {"Salles de Foudre", "Donjon d’Utgarde", "Le Nexus", "Ahn’kahet"},
        correct = 1,
        explanation = "Halls of Lightning = titan/pics."
    }, {
        id = "dungeon_0024",
        question = "Quel donjon WotLK est une nécropole nérubienne dans les profondeurs de Dragonblight ?",
        answers = {"Ahn’kahet : l’Ancien royaume", "Salles de Pierre", "Le Nexus", "Fort Pourpre"},
        correct = 1,
        explanation = "Ahn’kahet est en Désolation des dragons."
    }, {
        id = "dungeon_0025",
        question = "Quel donjon WotLK se déroule dans une bibliothèque/forteresse violette à Dalaran (proche) ?",
        answers = {"Le Fort Pourpre", "Le Nexus", "Salles de Pierre", "Drak’Tharon"},
        correct = 1,
        explanation = "Violet Hold est lié à Dalaran."
    }, {
        id = "dungeon_0026",
        question = "Quel donjon WotLK est une citadelle drakkari dans Zul’Drak ?",
        answers = {"Drak’Tharon", "Ahn’kahet", "Salles de Foudre", "Gundrak"},
        correct = 4,
        explanation = "Gundrak est le donjon drakkari de Zul’Drak."
    }, {
        id = "dungeon_0027",
        question = "Quel donjon WotLK est une forge/titan en Storm Peaks centrée sur Brann (quêtes) ?",
        answers = {"Salles de Pierre", "Salles de Reflet", "Utgarde Pinnacle", "Le Nexus"},
        correct = 1,
        explanation = "Halls of Stone = titan/Brann."
    }, {
        id = "dungeon_0028",
        question = "Quel donjon WotLK fait partie de la trilogie ICC (avec la Forge des âmes) ?",
        answers = {"Fosse de Saron", "Gundrak", "Le Nexus", "Salles de Foudre"},
        correct = 1,
        explanation = "Pit of Saron est lié à ICC."
    }, {
        id = "dungeon_0029",
        question = "Quel donjon WotLK est directement dans ICC et lié aux esprits/illusions ?",
        answers = {"Salles de Reflet", "Le Fort Pourpre", "Ahn’kahet", "Azjol-Nérub"},
        correct = 1,
        explanation = "Halls of Reflection = ICC 5 joueurs."
    }, {
        id = "dungeon_0030",
        question = "Quel donjon classique est le plus grand donjon 'ville' de Blackrock Mountain ?",
        answers = {"Profondeurs de Rochenoire", "Sommet de Rochenoire", "Scholomance", "Stratholme"},
        correct = 1,
        explanation = "BRD est l'immense donjon de la Montagne."
    }, {
        id = "dungeon_0031",
        question = "Quel donjon/raid classique est le 'Sommet de Rochenoire' (version supérieure) ?",
        answers = {"Pic Rochenoire", "Profondeurs de Rochenoire", "Gnomeregan", "Zul’Farrak"},
        correct = 1,
        explanation = "UBRS/LBRS = Blackrock Spire."
    }, {
        id = "dungeon_0032",
        question = "Quel donjon classique se situe à Tanaris et met en scène des trolls ?",
        answers = {"Zul’Farrak", "Zul’Gurub", "Zul’Aman", "Temple englouti"},
        correct = 1,
        explanation = "ZF est à Tanaris."
    }, {
        id = "dungeon_0033",
        question = "Quel donjon classique se situe en Mulgore/près de Thunder Bluff (entrée cavernes) ?",
        answers = {"Cavernes des Lamentations", "Kraal de Tranchebauge", "Gouffre de Ragefeu", "Maraudon"},
        correct = 1,
        explanation = "Wailing Caverns est dans les Tarides (proche Mulgore)."
    }, {
        id = "raid_0006",
        question = "Quel est le dernier boss de 'Repaire de l’Aile noire' (BWL) ?",
        answers = {"Nefarian", "Onyxia", "Ragnaros", "Hakkar"},
        correct = 1,
        explanation = "Nefarian est le boss final de BWL."
    }, {
        id = "raid_0007",
        question = "Quel raid classique se déroule dans un temple en Silithus, lié aux qiraji ?",
        answers = {"Ahn’Qiraj", "Zul’Gurub", "Naxxramas", "BWL"},
        correct = 1,
        explanation = "AQ est en Silithus."
    }, {
        id = "raid_0008",
        question = "Quel est le boss final de 'Temple d’Ahn’Qiraj' (AQ40) ?",
        answers = {"C’Thun", "Ouro", "Fankriss", "Huhuran"},
        correct = 1,
        explanation = "C’Thun est le boss final d’AQ40."
    }, {
        id = "raid_0009",
        question = "Quel est le boss final de Naxxramas (version WotLK) ?",
        answers = {"Kel’Thuzad", "Sapphiron", "Anub’Rekhan", "Gothik"},
        correct = 1,
        explanation = "Kel’Thuzad est le boss final de Naxx."
    }, {
        id = "raid_0010",
        question = "Quel raid TBC est la tour magique emblématique avec de nombreux boss (dont le Prince Malchezaar) ?",
        answers = {"Karazhan", "Temple Noir", "Hyjal", "Donjon de la Tempête"},
        correct = 1,
        explanation = "Karazhan est le raid emblématique de TBC."
    }, {
        id = "raid_0011",
        question = "Quel est le boss final du raid 'Temple Noir' (TBC) ?",
        answers = {"Illidan Hurlorage", "Kael’thas", "Kil’jaeden", "Archimonde"},
        correct = 1,
        explanation = "Illidan est le boss final du Temple Noir."
    }, {
        id = "raid_0012",
        question = "Quel est le boss final du raid 'Plateau du Puits de Soleil' (TBC) ?",
        answers = {"Kil’jaeden", "Illidan", "Vashj", "Magtheridon"},
        correct = 1,
        explanation = "Kil’jaeden est le boss final de Sunwell."
    }, {
        id = "raid_0013",
        question = "Quel raid TBC se déroule au Mont Hyjal et met en scène Archimonde ?",
        answers = {"Bataille du mont Hyjal", "Temple Noir", "Karazhan", "SSC"},
        correct = 1,
        explanation = "Archimonde est affronté à Hyjal."
    }, {
        id = "raid_0014",
        question = "Quel raid TBC est connu pour Dame Vashj (boss final) ?",
        answers = {"Caverne du sanctuaire du Serpent", "Karazhan", "Temple Noir", "Zul’Aman"},
        correct = 1,
        explanation = "Lady Vashj est au SSC."
    }, {
        id = "raid_0015",
        question = "Quel raid WotLK se déroule sur un dragon (mini-raid) dans le sanctum obsidien ?",
        answers = {"Le Sanctum Obsidien", "Naxxramas", "Ulduar", "ICC"},
        correct = 1,
        explanation = "Sartharion est au Sanctum Obsidien."
    }, {
        id = "raid_0016",
        question = "Quel est le boss principal du 'Sanctum Obsidien' ?",
        answers = {"Sartharion", "Malygos", "Halion", "Sindragosa"},
        correct = 1,
        explanation = "Sartharion est le boss du Sanctum Obsidien."
    }, {
        id = "raid_0017",
        question = "Quel raid WotLK se déroule dans l'œil de l'éternité ?",
        answers = {"L’Œil de l’éternité", "Ulduar", "Naxxramas", "Le Sanctum Rubis"},
        correct = 1,
        explanation = "Malygos est à l’Œil de l’éternité."
    }, {
        id = "raid_0018",
        question = "Quel est le boss du raid 'L’Œil de l’éternité' ?",
        answers = {"Malygos", "Sartharion", "Halion", "Yogg-Saron"},
        correct = 1,
        explanation = "Malygos est l'Aspect du vol bleu (historique)."
    }, {
        id = "raid_0019",
        question = "Quel raid WotLK se déroule dans un colisée et mène à Anub’arak en fin ?",
        answers = {"L’Épreuve du croisé", "Naxxramas", "Ulduar", "Sanctum Rubis"},
        correct = 1,
        explanation = "ToC se termine par Anub’arak."
    }, {
        id = "raid_0020",
        question = "Quel est le boss final de 'L’Épreuve du croisé' (WotLK) ?",
        answers = {"Anub’arak", "Le Roi-Liche", "Arthas (ombre)", "Halion"},
        correct = 1,
        explanation = "Anub’arak est le boss final de ToC."
    }, {
        id = "raid_0021",
        question = "Quel raid WotLK se déroule dans le sanctum rubis et met en scène un dragon du vol rouge corrompu ?",
        answers = {"Le Sanctum Rubis", "Ulduar", "Naxxramas", "Le Sanctum Obsidien"},
        correct = 1,
        explanation = "Le raid tourne autour d'Halion."
    }, {
        id = "raid_0022",
        question = "Quel est le boss du 'Sanctum Rubis' (WotLK) ?",
        answers = {"Halion", "Malygos", "Sartharion", "Razorscale"},
        correct = 1,
        explanation = "Halion est le boss du Sanctum Rubis."
    }, {
        id = "raid_0023",
        question = "Quel raid Cataclysm se déroule dans les Cavernes du temps version dragon (lié au Crépuscule) ?",
        answers = {"Bastion du Crépuscule", "Cœur du Magma", "Trône des Quatre Vents", "Âme des Dragons"},
        correct = 1,
        explanation = "Cho’gall est à Bastion du Crépuscule."
    }, {
        id = "raid_0024",
        question = "Quel est le boss final de 'Bastion du Crépuscule' ?",
        answers = {"Sinestra (héroïque) / Cho’gall (normal)", "Nefarian", "Aile-de-Mort", "Ragnaros"},
        correct = 1,
        explanation = "Cho’gall est final en normal, Sinestra en héroïque."
    }, {
        id = "raid_0025",
        question = "Quel raid Cataclysm se déroule sur des plateformes aériennes (Al’Akir) ?",
        answers = {"Trône des Quatre Vents", "Cœur du Magma", "Bastion du Crépuscule", "Âme des Dragons"},
        correct = 1,
        explanation = "Al’Akir est au Trône des Quatre Vents."
    }, {
        id = "raid_0026",
        question = "Quel est le boss final de 'Trône des Quatre Vents' ?",
        answers = {"Al’Akir", "Ragnaros", "Cho’gall", "Aile-de-Mort"},
        correct = 1,
        explanation = "Al’Akir est le boss final."
    }, {
        id = "raid_0027",
        question = "Quel raid Cataclysm met en scène Ragnaros dans les Terres de Feu ?",
        answers = {"Terres de Feu", "Cœur du Magma", "Âme des Dragons", "Bastion du Crépuscule"},
        correct = 1,
        explanation = "Ragnaros revient aux Terres de Feu."
    }, {
        id = "raid_0028",
        question = "Quel est le boss final des 'Terres de Feu' ?",
        answers = {"Ragnaros", "Baleroc", "Shannox", "Alysrazor"},
        correct = 1,
        explanation = "Ragnaros est le final."
    }, {
        id = "raid_0029",
        question = "Quel raid Cataclysm est centré sur Aile-de-Mort ?",
        answers = {"Âme des Dragons", "Bastion du Crépuscule", "Cœur du Magma", "Trône des Quatre Vents"},
        correct = 1,
        explanation = "Dragon Soul = Deathwing."
    }, {
        id = "raid_0030",
        question = "Quel est le boss final de 'Âme des Dragons' ?",
        answers = {"Aile-de-Mort", "Cho’gall", "Ragnaros", "Nefarian"},
        correct = 1,
        explanation = "Deathwing est le boss final."
    }, {
        id = "raid_0031",
        question = "Quel raid MoP est le premier grand raid et se déroule dans le caveau mogu ?",
        answers = {"Caveaux Mogu’shan", "Cœur de la Peur", "Terrasse du Printemps éternel", "Siège d’Orgrimmar"},
        correct = 1,
        explanation = "MSV = premier raid MoP."
    }, {
        id = "raid_0032",
        question = "Quel est le boss final des 'Caveaux Mogu’shan' ?",
        answers = {"Volonté de l’Empereur", "Gara’jal", "Elegon", "La Garde de pierre"},
        correct = 1,
        explanation = "La Volonté de l’Empereur conclut MSV."
    }, {
        id = "raid_0033",
        question = "Quel raid MoP est centré sur les mantides et Sha (Throne of Fear) ?",
        answers = {"Cœur de la Peur", "Terrasse du Printemps éternel", "Caveaux Mogu’shan", "Ordalie"},
        correct = 1,
        explanation = "Heart of Fear = mantides."
    }, {
        id = "raid_0034",
        question = "Quel raid MoP est le grand siège final contre Garrosh ?",
        answers = {"Siège d’Orgrimmar", "Terrasse du Printemps éternel", "Ordalie", "Trône du Tonnerre"},
        correct = 1,
        explanation = "SoO se termine sur Garrosh."
    }, {
        id = "raid_0035",
        question = "Quel est le boss final du 'Siège d’Orgrimmar' ?",
        answers = {"Garrosh Hurlenfer", "Anduin", "Thrall", "Vol’jin"},
        correct = 1,
        explanation = "Garrosh est le boss final de SoO."
    }, {
        id = "class_0004",
        question = "Quelle classe utilise principalement la Rage (Warrior) ?",
        answers = {"Guerrier", "Mage", "Prêtre", "Druide"},
        correct = 1,
        explanation = "Le Guerrier utilise la Rage."
    }, {
        id = "class_0005",
        question = "Quelle classe utilise la Mana et peut invoquer des démons ?",
        answers = {"Démoniste", "Voleur", "Guerrier", "Chasseur"},
        correct = 1,
        explanation = "Le Démoniste invoque des serviteurs."
    }, {
        id = "class_0006",
        question = "Quelle classe possède un familier permanent et utilise souvent la Concentration (historique) ?",
        answers = {"Chasseur", "Mage", "Paladin", "Moine"},
        correct = 1,
        explanation = "Le Chasseur combat avec un familier."
    }, {
        id = "class_0007",
        question = "Quelle classe peut ressusciter en combat avec 'Renaissance' (sort emblématique) ?",
        answers = {"Druide", "Prêtre", "Paladin", "Chaman"},
        correct = 1,
        explanation = "Renaissance est emblématique du Druide."
    }, {
        id = "class_0008",
        question = "Quelle classe a accès à 'Bénédiction de protection' (BoP) (sort emblématique) ?",
        answers = {"Paladin", "Prêtre", "Mage", "Voleur"},
        correct = 1,
        explanation = "BoP est un sort paladin classique."
    }, {
        id = "class_0009",
        question = "Quelle classe peut se téléporter vers des portails de ville (sorts de portails) ?",
        answers = {"Mage", "Démoniste", "Prêtre", "Chaman"},
        correct = 1,
        explanation = "Les portails sont caractéristiques du Mage."
    }, {
        id = "class_0010",
        question = "Quelle classe dispose d'un 'Totem de vague de mana' (historique) ?",
        answers = {"Chaman", "Druide", "Paladin", "Chasseur"},
        correct = 1,
        explanation = "Les totems de mana sont chaman."
    }, {
        id = "class_0011",
        question = "Quelle classe peut utiliser 'Feindre la mort' ?",
        answers = {"Chasseur", "Voleur", "Moine", "Démoniste"},
        correct = 1,
        explanation = "Feign Death est un outil chasseur."
    }, {
        id = "class_0012",
        question = "Quelle classe peut se camoufler (Furtivité) ?",
        answers = {"Voleur", "Guerrier", "Paladin", "Chaman"},
        correct = 1,
        explanation = "La Furtivité est signature du Voleur."
    }, {
        id = "class_0013",
        question = "Quelle classe peut contrôler les morts-vivants (sort) selon versions ?",
        answers = {"Prêtre", "Mage", "Chasseur", "Guerrier"},
        correct = 1,
        explanation = "Le prêtre a eu des contrôles/peurs spécifiques."
    }, {
        id = "class_0014",
        question = "Quelle classe a une spécialisation 'Ombre' emblématique ?",
        answers = {"Prêtre", "Paladin", "Chaman", "Guerrier"},
        correct = 1,
        explanation = "Shadow Priest = prêtre ombre."
    }, {
        id = "class_0015",
        question = "Quelle classe introduite à WotLK utilise la 'Puissance runique' ?",
        answers = {"Chevalier de la mort", "Moine", "Démoniste", "Chasseur de démons"},
        correct = 1,
        explanation = "Le DK utilise runes + puissance runique."
    }, {
        id = "class_0016",
        question = "Quelle classe peut poser une 'Pierre de soins' (Healthstone) ?",
        answers = {"Démoniste", "Mage", "Prêtre", "Chaman"},
        correct = 1,
        explanation = "La pierre de soins vient du démoniste."
    }, {
        id = "class_0017",
        question = "Quelle classe peut invoquer un 'Rituel d’invocation' (sum) ?",
        answers = {"Démoniste", "Mage", "Chasseur", "Druide"},
        correct = 1,
        explanation = "Les portails d'invocation sont démoniste."
    }, {
        id = "class_0018",
        question = "Quelle classe peut porter des boucliers et soigner (classique) ?",
        answers = {"Prêtre", "Voleur", "Mage", "Chasseur"},
        correct = 1,
        explanation = "Le prêtre soigne et peut porter un bouclier (off-hand)."
    }, {
        id = "class_0019",
        question = "Quel tank porte souvent une armure en plaques et utilise un bouclier (classique) ?",
        answers = {"Guerrier", "Voleur", "Démoniste", "Chasseur"},
        correct = 1,
        explanation = "Le guerrier tank classique est emblématique."
    }, {
        id = "class_0020",
        question = "Quelle classe a un sort emblématique 'Horion de flammes' (Flame Shock) ?",
        answers = {"Chaman", "Mage", "Démoniste", "Prêtre"},
        correct = 1,
        explanation = "Flame Shock est chaman."
    }, {
        id = "class_0021",
        question = "Quelle classe a un sort emblématique 'Métamorphose' (sheep) ?",
        answers = {"Mage", "Druide", "Prêtre", "Chaman"},
        correct = 1,
        explanation = "Polymorph = Mage."
    }, {
        id = "class_0022",
        question = "Quelle classe a un sort emblématique 'Charge' ?",
        answers = {"Guerrier", "Paladin", "Moine", "Chasseur"},
        correct = 1,
        explanation = "Charge est signature du guerrier."
    }, {
        id = "class_0023",
        question = "Quelle classe peut poser des pièges (traps) ?",
        answers = {"Chasseur", "Voleur", "Mage", "Prêtre"},
        correct = 1,
        explanation = "Les pièges sont chasseur."
    }, {
        id = "class_0024",
        question = "Quelle classe est historiquement liée aux 'Auras' ?",
        answers = {"Paladin", "Druide", "Mage", "Voleur"},
        correct = 1,
        explanation = "Les auras sont paladin (historique)."
    }, {
        id = "class_0025",
        question = "Quelle classe peut se transformer en 'forme de voyage' ?",
        answers = {"Druide", "Chaman", "Paladin", "Prêtre"},
        correct = 1,
        explanation = "Travel Form est druidique."
    }, {
        id = "class_0026",
        question = "Quelle classe a un sort emblématique 'Totem Furie-des-vents' (Windfury) ?",
        answers = {"Chaman", "Guerrier", "Voleur", "Druide"},
        correct = 1,
        explanation = "Windfury = chaman."
    }, {
        id = "class_0027",
        question = "Quelle classe peut dissiper les malédictions (curse) de manière emblématique ?",
        answers = {"Mage", "Guerrier", "Voleur", "Chasseur"},
        correct = 1,
        explanation = "Decurse est classiquement associé au mage (selon versions)."
    }, {
        id = "class_0028",
        question = "Quelle classe a un sort emblématique 'Bouclier divin' (bulle) ?",
        answers = {"Paladin", "Prêtre", "Chaman", "Mage"},
        correct = 1,
        explanation = "Divine Shield = paladin."
    }, {
        id = "class_0029",
        question = "Quelle classe de MoP est basée sur l'Énergie/Chi ?",
        answers = {"Moine", "DK", "Mage", "Démoniste"},
        correct = 1,
        explanation = "Le Moine utilise Chi (selon spé) + énergie."
    }, {
        id = "class_0030",
        question = "Quelle classe de Legion utilise la Fureur et se déplace très vite (double saut) ?",
        answers = {"Chasseur de démons", "Druide", "Voleur", "Guerrier"},
        correct = 1,
        explanation = "Le DH utilise la Fureur."
    }, {
        id = "class_0031",
        question = "Quelle classe est historiquement le seul 'tank en cuir' sur plusieurs extensions ?",
        answers = {"Druide (ours)", "Voleur", "Mage", "Prêtre"},
        correct = 1,
        explanation = "Le druide ours tank en cuir (historiquement)."
    }, {
        id = "class_0032",
        question = "Quelle classe dispose d'un sort emblématique 'Ankh' (réincarnation) ?",
        answers = {"Chaman", "Paladin", "Druide", "Prêtre"},
        correct = 1,
        explanation = "La réincarnation (Ankh) est chaman."
    }, {
        id = "class_0033",
        question = "Quelle classe est associée au sort 'Dissipation de la magie' (Dispel Magic) (historique) ?",
        answers = {"Prêtre", "Guerrier", "Voleur", "Chasseur"},
        correct = 1,
        explanation = "Le prêtre dispel la magie (selon versions)."
    }, {
        id = "pvp_0001",
        question = "Quel champ de bataille oppose Horde/Alliance pour capturer des drapeaux (classique) ?",
        answers = {"Goulet des Chanteguerres", "Bassin d’Arathi", "Vallée d’Alterac", "Île des Conquérants"},
        correct = 1,
        explanation = "WSG = capture de drapeau."
    }, {
        id = "pvp_0002",
        question = "Quel champ de bataille est une grande guerre de faction avec PNJ et objectifs multiples (classique) ?",
        answers = {"Vallée d’Alterac", "Goulet des Chanteguerres", "Bassin d’Arathi", "Rivage des Anciens"},
        correct = 1,
        explanation = "AV est un champ de bataille massif."
    }, {
        id = "pvp_0003",
        question = "Quel champ de bataille se joue sur des points à contrôler (ressources) ?",
        answers = {"Bassin d’Arathi", "Goulet des Chanteguerres", "Vallée d’Alterac", "Arène de Nagrand"},
        correct = 1,
        explanation = "AB = contrôle de bases."
    }, {
        id = "pvp_0004",
        question = "Quelle arène TBC est un cercle avec piliers au centre et une herbe verte ?",
        answers = {"Arène de Nagrand", "Arène des Tranchantes", "Arène de Dalaran", "Arène de Ruines de Lordaeron"},
        correct = 1,
        explanation = "Nagrand Arena est la plus iconique."
    }, {
        id = "pvp_0005",
        question = "Quelle arène WotLK possède des caisses qui montent/descendent ?",
        answers = {"Arène de Dalaran", "Arène de Nagrand", "Arène des Tranchantes", "Arène de Gurubashi"},
        correct = 1,
        explanation = "Dalaran Arena a des plateformes."
    }, {
        id = "pvp_0006",
        question = "Quel champ de bataille WotLK met en scène un débarquement et la destruction de murs au moyen de véhicules ?",
        answers = {"Rivage des Anciens", "Île des Conquérants", "Bassin d’Arathi", "Goulet des Chanteguerres"},
        correct = 1,
        explanation = "Strand of the Ancients = sièges/portes."
    }, {
        id = "pvp_0007",
        question = "Quel champ de bataille WotLK mélange prise de points et bataille de forteresse (véhicules) ?",
        answers = {"Île des Conquérants", "Rivage des Anciens", "Vallée d’Alterac", "Temple de Kotmogu"},
        correct = 1,
        explanation = "IoC = forteresse + ateliers."
    }, {
        id = "pvp_0008",
        question = "Quel événement JcJ mondial classique se déroule à Strangleronce avec un anneau ?",
        answers = {"Arène de Gurubashi", "Portes d’Ahn’Qiraj", "Tournoi d’Argent", "Tol Barad"},
        correct = 1,
        explanation = "Gurubashi Arena est en Strangleronce."
    }, {
        id = "pvp_0009",
        question = "Quel est le nom de la monnaie JcJ historique des BG (avant de multiples refontes) ?",
        answers = {"Marques d’honneur", "Insignes de justice", "Éclats d’esprit", "Sceaux d’Illidari"},
        correct = 1,
        explanation = "Les marques d'honneur venaient des BG."
    }, {
        id = "pvp_0010",
        question = "Quel rang/format d’arène est le plus commun pour l’esport WoW ?",
        answers = {"3c3", "1c1", "10c10", "40c40"},
        correct = 1,
        explanation = "Le format 3v3 domine l’arène compétitive."
    }, {
        id = "pvp_0011",
        question = "Quel BG MoP se joue avec une orbe à porter pour marquer des points ?",
        answers = {"Temple de Kotmogu", "Goulet des Chanteguerres", "Bassin d’Arathi", "Rivage des Anciens"},
        correct = 1,
        explanation = "Kotmogu = orbes."
    }, {
        id = "pvp_0012",
        question = "Quel BG MoP se joue sur des chariots de mine à capturer ?",
        answers = {"Mines d’Éclargent", "Temple de Kotmogu", "Vallée d’Alterac", "Œil du cyclone"},
        correct = 1,
        explanation = "Silvershard Mines = chariots."
    }, {
        id = "pvp_0013",
        question = "Quel BG TBC propose contrôle de points et une capture de drapeau au centre ?",
        answers = {"Œil du cyclone", "Bassin d’Arathi", "Goulet des Chanteguerres", "Vallée d’Alterac"},
        correct = 1,
        explanation = "Eye of the Storm mélange mécaniques."
    }, {
        id = "pvp_0014",
        question = "Quel titre JcJ prestigieux est historiquement lié au top arène ?",
        answers = {"Gladiateur", "Explorateur", "Conquérant", "Artisan"},
        correct = 1,
        explanation = "Gladiateur est lié au haut classement arène."
    }, {
        id = "pvp_0015",
        question = "Quel BG Cataclysm est une lutte pour des drapeaux et un chariot (style) ?",
        answers = {"Pics-Jumeaux", "Gilnéas", "Temple de Kotmogu", "Bassin d’Arathi"},
        correct = 1,
        explanation = "Twin Peaks est un CTF (variante WSG)."
    }, {
        id = "pvp_0016",
        question = "Quel BG Cataclysm est un contrôle de points sur une île (3 bases) ?",
        answers = {"La bataille de Gilnéas", "Bassin d’Arathi", "Œil du cyclone", "Vallée d’Alterac"},
        correct = 1,
        explanation = "Battle for Gilneas = 3 points."
    }, {
        id = "pvp_0017",
        question = "Quel mode JcJ instancié met en scène 10 joueurs et objectifs variés ?",
        answers = {"Champ de bataille", "Donjon mythique", "Raid", "Expédition"},
        correct = 1,
        explanation = "Un BG oppose 10+ joueurs selon format."
    }, {
        id = "pvp_0018",
        question = "Quel champ de bataille classique est le plus court, souvent 'speedrun' ?",
        answers = {"Goulet des Chanteguerres", "Vallée d’Alterac", "Bassin d’Arathi", "Rivage des Anciens"},
        correct = 1,
        explanation = "WSG peut se terminer rapidement."
    }, {
        id = "pvp_0019",
        question = "Quel BG met en scène une carte circulaire avec un centre et des ponts (vue connue) ?",
        answers = {"Œil du cyclone", "Bassin d’Arathi", "Vallée d’Alterac", "Mines d’Éclargent"},
        correct = 1,
        explanation = "EotS a une structure centrale."
    }, {
        id = "pvp_0020",
        question = "Quel système récompense souvent l'équipement JcJ par paliers de saison ?",
        answers = {"Saisons JcJ", "Quêtes journalières", "Réputation neutre", "Métiers"},
        correct = 1,
        explanation = "Le JcJ compétitif suit des saisons."
    }, {
        id = "prof_0001",
        question = "Quel métier permet de fabriquer des potions et flacons ?",
        answers = {"Alchimie", "Enchantement", "Joaillerie", "Travail du cuir"},
        correct = 1,
        explanation = "Alchimie = potions/élixirs/flacons."
    }, {
        id = "prof_0002",
        question = "Quel métier permet d'enchanter des armes et armures ?",
        answers = {"Enchantement", "Couture", "Forge", "Ingénierie"},
        correct = 1,
        explanation = "Enchantement applique des enchants."
    }, {
        id = "prof_0003",
        question = "Quel métier récolte des plantes ?",
        answers = {"Herboristerie", "Minage", "Dépeçage", "Pêche"},
        correct = 1,
        explanation = "Herbo = plantes."
    }, {
        id = "prof_0004",
        question = "Quel métier récolte du minerai ?",
        answers = {"Minage", "Herboristerie", "Cuisine", "Couture"},
        correct = 1,
        explanation = "Minage = minerais/pierres."
    }, {
        id = "prof_0005",
        question = "Quel métier permet de créer des armes/armures en métal ?",
        answers = {"Forge", "Travail du cuir", "Couture", "Alchimie"},
        correct = 1,
        explanation = "Forge = pièces métal."
    }, {
        id = "prof_0006",
        question = "Quel métier permet de fabriquer des sacs en tissu (historiquement) ?",
        answers = {"Couture", "Forge", "Joaillerie", "Ingénierie"},
        correct = 1,
        explanation = "Couture = sacs/étoffes."
    }, {
        id = "prof_0007",
        question = "Quel métier permet de créer des lunettes, gadgets et explosifs ?",
        answers = {"Ingénierie", "Forge", "Alchimie", "Cuisine"},
        correct = 1,
        explanation = "Ingénierie = gadgets/bombes."
    }, {
        id = "prof_0008",
        question = "Quel métier permet de fabriquer des armures en cuir et maille (souvent) ?",
        answers = {"Travail du cuir", "Couture", "Forge", "Enchantement"},
        correct = 1,
        explanation = "Leatherworking = cuir."
    }, {
        id = "prof_0009",
        question = "Quel métier permet de sertir des gemmes et fabriquer des bijoux ?",
        answers = {"Joaillerie", "Enchantement", "Alchimie", "Calligraphie"},
        correct = 1,
        explanation = "Jewelcrafting = gemmes/bijoux."
    }, {
        id = "prof_0010",
        question = "Quel métier permet de créer des glyphes (historiquement) et des parchemins ?",
        answers = {"Calligraphie", "Couture", "Forge", "Dépeçage"},
        correct = 1,
        explanation = "Inscription = glyphes/parchemins."
    }, {
        id = "prof_0011",
        question = "Quel métier secondaire permet de préparer des plats donnant des buffs ?",
        answers = {"Cuisine", "Pêche", "Secourisme", "Archéologie"},
        correct = 1,
        explanation = "Cuisine = nourriture buff."
    }, {
        id = "prof_0012",
        question = "Quel métier secondaire permet de pêcher poissons et objets ?",
        answers = {"Pêche", "Cuisine", "Minage", "Herboristerie"},
        correct = 1,
        explanation = "Pêche = poissons."
    }, {
        id = "prof_0013",
        question = "Quel métier secondaire est lié aux bandages (historiquement) ?",
        answers = {"Secourisme", "Cuisine", "Pêche", "Alchimie"},
        correct = 1,
        explanation = "First Aid = bandages (historique)."
    }, {
        id = "prof_0014",
        question = "Quel métier de récolte utilise les cadavres de bêtes pour obtenir cuir/peaux ?",
        answers = {"Dépeçage", "Minage", "Herboristerie", "Pêche"},
        correct = 1,
        explanation = "Skinning = cuir/peaux."
    }, {
        id = "prof_0015",
        question = "Quel métier est souvent associé à la création de pierres précieuses taillées ?",
        answers = {"Joaillerie", "Forge", "Couture", "Calligraphie"},
        correct = 1,
        explanation = "Joaillerie taille les gemmes."
    }, {
        id = "prof_0016",
        question = "Quel métier peut produire des améliorations temporaires d'armes (huiles, etc.) selon versions ?",
        answers = {"Alchimie", "Forge", "Couture", "Joaillerie"},
        correct = 1,
        explanation = "Alchimie fournit de nombreux consommables."
    }, {
        id = "prof_0017",
        question = "Quel métier est lié aux composants d'enchantement (désenchanter) ?",
        answers = {"Enchantement", "Calligraphie", "Alchimie", "Ingénierie"},
        correct = 1,
        explanation = "Seul enchantement désenchante."
    }, {
        id = "prof_0018",
        question = "Quel couple récolte/fabri est classique pour le travail du cuir ?",
        answers = {"Dépeçage + Travail du cuir", "Minage + Couture", "Herboristerie + Forge", "Pêche + Joaillerie"},
        correct = 1,
        explanation = "Dépeçage alimente le travail du cuir."
    }, {
        id = "prof_0019",
        question = "Quel couple récolte/fabri est classique pour la forge ?",
        answers = {"Minage + Forge", "Herboristerie + Forge", "Dépeçage + Forge", "Pêche + Forge"},
        correct = 1,
        explanation = "Minage alimente la forge."
    }, {
        id = "prof_0020",
        question = "Quel couple récolte/fabri est classique pour l’alchimie ?",
        answers = {"Herboristerie + Alchimie", "Minage + Alchimie", "Dépeçage + Alchimie", "Pêche + Alchimie"},
        correct = 1,
        explanation = "Herbo alimente l’alchimie."
    }, {
        id = "item_0001",
        question = "Quel est le nom du marteau légendaire associé à Thrall (historique) ?",
        answers = {"Doomhammer", "Frostmourne", "Ashbringer", "Sulfuras"},
        correct = 1,
        explanation = "Doomhammer est lié à Thrall/Orcs."
    }, {
        id = "item_0002",
        question = "Quel est le nom de l'épée légendaire 'Porte-cendres' ?",
        answers = {"Ashbringer", "Gorehowl", "Frostmourne", "Thunderfury"},
        correct = 1,
        explanation = "Ashbringer = Porte-cendres."
    }, {
        id = "item_0003",
        question = "Quel est le nom de la légendaire épée liée au vent et au tonnerre (Vanilla) ?",
        answers = {"Thunderfury", "Sulfuras", "Atiesh", "Gorehowl"},
        correct = 1,
        explanation = "Thunderfury, Blessed Blade of the Windseeker."
    }, {
        id = "item_0004",
        question = "Quel est le nom du bâton légendaire lié à Naxxramas (classique) ?",
        answers = {"Atiesh", "Val’anyr", "Dragonwrath", "Fangs of the Father"},
        correct = 1,
        explanation = "Atiesh vient de Naxx (classique)."
    }, {
        id = "item_0005",
        question = "Quel est le nom du marteau légendaire soigneur d’Ulduar (WotLK) ?",
        answers = {"Val’anyr", "Sulfuras", "Atiesh", "Shadowmourne"},
        correct = 1,
        explanation = "Val’anyr, marteau des rois anciens."
    }, {
        id = "item_0006",
        question = "Quel est le nom de la hache emblématique de Grom/Garrosh ?",
        answers = {"Gorehowl", "Doomhammer", "Ashbringer", "Arcanite Reaper"},
        correct = 1,
        explanation = "Gorehowl est liée aux Hurlenfer."
    }, {
        id = "item_0007",
        question = "Quel est le nom de la légendaire hache à deux mains de WotLK issue d’ICC ?",
        answers = {"Shadowmourne", "Val’anyr", "Atiesh", "Sulfuras"},
        correct = 1,
        explanation = "Shadowmourne est liée à ICC."
    }, {
        id = "item_0008",
        question = "Quelle monture est associée à la Liche Kel’Thuzad (thématique) ?",
        answers = {"Destrier de givre (thème)", "Drake du Néant", "Cheval de guerre squelettique", "Sabre de givre"},
        correct = 1,
        explanation = "Le thème givre est emblématique du Fléau (varie selon contenu)."
    }, {
        id = "item_0009",
        question = "Quel objet est souvent associé à la résurrection en raid (battle rez) pour druide ?",
        answers = {"Renaissance", "Ankh", "Pierre d'âme", "Bénédiction de vie"},
        correct = 1,
        explanation = "Renaissance = battle rez druide."
    }, {
        id = "item_0010",
        question = "Quel consommable est typiquement une 'pierre' créée par un démoniste ?",
        answers = {"Pierre de soins", "Pierre de foyer", "Pierre de mage", "Pierre de pêche"},
        correct = 1,
        explanation = "Healthstone = démoniste."
    }, {
        id = "faction_0001",
        question = "Quelle faction est la faction principale des paladins/chevaliers de l’Alliance à Vanilla ?",
        answers = {"La Main d’Argent", "La Lame d’Ébène", "Les Kirin Tor", "Les Gobelins"},
        correct = 1,
        explanation = "La Main d’Argent est l’ordre paladin historique."
    }, {
        id = "faction_0002",
        question = "Quelle faction neutre est associée à la ville de Shattrath (TBC) ?",
        answers = {"Les Sha’tar", "La Croisade écarlate", "Le Fléau", "La Voile sanglante"},
        correct = 1,
        explanation = "Les Sha’tar sont au cœur de Shattrath."
    }, {
        id = "faction_0003",
        question = "Quelle faction est l'armée de la Lumière liée à Tirion (WotLK) ?",
        answers = {"La Croisade d’Argent", "Les Kirin Tor", "Les Saccage-soleil", "Les Oracles"},
        correct = 1,
        explanation = "Argent Crusade = Tirion."
    }, {
        id = "faction_0004",
        question = "Quelle faction de WotLK est liée aux DK libérés du Fléau ?",
        answers = {"La Lame d’Ébène", "La Main d’Argent", "Les Grumegueules", "Les Kalu’aks"},
        correct = 1,
        explanation = "Ebon Blade = DK."
    }, {
        id = "faction_0005",
        question = "Quelle faction de Norfendre est composée d'hommes morses pacifiques ?",
        answers = {"Les Kalu’aks", "Les Fils d’Hodir", "L’Accord du Repos du ver", "Les Oracles"},
        correct = 1,
        explanation = "Kalu’aks = tuskarr."
    }, {
        id = "faction_0006",
        question = "Quelle faction de Norfendre est liée aux géants et à l'enchantement d'épaule (réputation) ?",
        answers = {"Les Fils d’Hodir", "Les Kalu’aks", "Les Saccage-soleil", "Les Oracles"},
        correct = 1,
        explanation = "Sons of Hodir = enchants épaules (hist.)."
    }, {
        id = "faction_0007",
        question = "Quelle faction de Norfendre est composée de mages de l'Alliance à Dalaran ?",
        answers = {"Le Concordat argenté", "Les Saccage-soleil", "La Croisade d’Argent", "Les Fils d’Hodir"},
        correct = 1,
        explanation = "Silver Covenant = côté Alliance."
    }, {
        id = "faction_0008",
        question = "Quelle faction de Norfendre est composée de mages de la Horde à Dalaran ?",
        answers = {"Les Saccage-soleil", "Le Concordat argenté", "Les Kirin Tor", "La Lame d’Ébène"},
        correct = 1,
        explanation = "Sunreavers = côté Horde."
    }, {
        id = "faction_0009",
        question = "Quelle faction de Norfendre est liée aux dragons rouges (WotLK) ?",
        answers = {"L’Accord du Repos du ver", "Les Oracles", "Les Kalu’aks", "La Croisade d’Argent"},
        correct = 1,
        explanation = "Wyrmrest Accord = dragons rouges."
    }, {
        id = "faction_0010",
        question = "Quelle faction est la coalition de mages gouvernant Dalaran ?",
        answers = {"Les Kirin Tor", "La Main d’Argent", "Les Sha’tar", "Les Saccage-soleil"},
        correct = 1,
        explanation = "Kirin Tor = Dalaran."
    }};

    local Q2 = {{
        id = "wow2_0001",
        question = "Quel est le nom du chef des Défias dans les Mortemines (Vanilla) ?",
        answers = {"Edwin VanCleef", "Rend Main-Noire", "Arugal", "Mograine"},
        correct = 1,
        explanation = "Edwin VanCleef est le leader des Défias et boss final des Mortemines."
    }, {
        id = "wow2_0002",
        question = "Quelle ville gobeline est connue pour être une zone neutre de commerce (Vanilla) ?",
        answers = {"Gadgetzan", "Mulgore", "Hurlevent", "Lune-d’Argent"},
        correct = 1,
        explanation = "Gadgetzan (Tanaris) est une ville gobeline neutre."
    }, {
        id = "wow2_0003",
        question = "Quel boss dragon est au sommet du raid 'Repaire de l’Aile noire' ?",
        answers = {"Nefarian", "Onyxia", "Sartharion", "Malygos"},
        correct = 1,
        explanation = "Nefarian est le boss final de BWL."
    }, {
        id = "wow2_0004",
        question = "Quel donjon classique se situe dans le désert de Tanaris et met en scène des trolls ?",
        answers = {"Zul’Farrak", "Zul’Gurub", "Zul’Aman", "Gnomeregan"},
        correct = 1,
        explanation = "Zul’Farrak est à Tanaris."
    }, {
        id = "wow2_0005",
        question = "Quelle ressource principale utilise un Mage (classique) ?",
        answers = {"Mana", "Rage", "Énergie", "Puissance runique"},
        correct = 1,
        explanation = "Le Mage utilise le Mana."
    }, {
        id = "wow2_0006",
        question = "Quel est le nom du continent où se trouve Orgrimmar ?",
        answers = {"Kalimdor", "Norfendre", "Royaumes de l’Est", "Pandarie"},
        correct = 1,
        explanation = "Orgrimmar est à Kalimdor (Durotar)."
    }, {
        id = "wow2_0007",
        question = "Quel est le boss final du raid 'Naxxramas' (version classique / WotLK) ?",
        answers = {"Kel’Thuzad", "Sapphiron", "Patchwerk", "Gothik"},
        correct = 1,
        explanation = "Kel’Thuzad est le boss final de Naxxramas."
    }, {
        id = "wow2_0008",
        question = "Quelle zone est associée au donjon 'Scholomance' (Vanilla) ?",
        answers = {"Maleterres de l’Ouest", "Maleterres de l’Est", "Les Hinterlands", "Arathi"},
        correct = 1,
        explanation = "Scholomance est lié à Caer Darrow, en Maleterres de l’Ouest."
    }, {
        id = "wow2_0009",
        question = "Quel ordre neutre est lié à Dalaran ?",
        answers = {"Kirin Tor", "Lame d’Ébène", "Main d’Argent", "Sha’tar"},
        correct = 1,
        explanation = "Les Kirin Tor gouvernent Dalaran."
    }, {
        id = "wow2_0010",
        question = "Quel est le nom du chef des Amani (trolls) très connu ?",
        answers = {"Zul’jin", "Vol’jin", "Jin’do", "Mandokir"},
        correct = 1,
        explanation = "Zul’jin est le chef emblématique des Amani."
    }, {
        id = "wow2_0011",
        question = "Qui est le fils de Terenas Menethil II ?",
        answers = {"Arthas", "Anduin", "Varian", "Kael’thas"},
        correct = 1,
        explanation = "Arthas Menethil est le prince de Lordaeron."
    }, {
        id = "wow2_0012",
        question = "Quel est le nom du monde d’où viennent les orcs avant Azeroth ?",
        answers = {"Draenor", "Argus", "Norfendre", "Kezan"},
        correct = 1,
        explanation = "Les orcs viennent de Draenor."
    }, {
        id = "wow2_0013",
        question = "Quel est le nom de la capitale neutre majeure de TBC ?",
        answers = {"Shattrath", "Dalaran", "Baie-du-Butin", "Gadgetzan"},
        correct = 1,
        explanation = "Shattrath est la grande ville neutre de l’Outreterre."
    }, {
        id = "wow2_0014",
        question = "Quel personnage est surnommé la 'Dame Noire' (Banshee Queen) ?",
        answers = {"Sylvanas", "Jaina", "Tyrande", "Alleria"},
        correct = 1,
        explanation = "Sylvanas Coursevent est la Banshee Queen."
    }, {
        id = "wow2_0015",
        question = "Qui est l’Aspect du Vol rouge ?",
        answers = {"Alexstrasza", "Ysera", "Nozdormu", "Malygos"},
        correct = 1,
        explanation = "Alexstrasza est la Lieuse-de-Vie."
    }, {
        id = "wow2_0016",
        question = "Qui est l’Aspect du Vol vert ?",
        answers = {"Ysera", "Malygos", "Neltharion", "Nozdormu"},
        correct = 1,
        explanation = "Ysera est liée au Rêve d’émeraude."
    }, {
        id = "wow2_0017",
        question = "Qui est l’Aspect du Vol bronze ?",
        answers = {"Nozdormu", "Ysera", "Malygos", "Alexstrasza"},
        correct = 1,
        explanation = "Nozdormu est lié au temps."
    }, {
        id = "wow2_0018",
        question = "Quel est l’ancien nom d’Aile-de-Mort ?",
        answers = {"Neltharion", "Nefarian", "Wrathion", "Kalecgos"},
        correct = 1,
        explanation = "Neltharion est devenu Deathwing."
    }, {
        id = "wow2_0019",
        question = "Quel peuple vénère les Loas ?",
        answers = {"Les Trolls", "Les Nains", "Les Draeneï", "Les Gnomes"},
        correct = 1,
        explanation = "Les Loas sont centraux dans la culture troll."
    }, {
        id = "wow2_0020",
        question = "Quel est le nom de l’épée runique d’Arthas en tant que Roi-Liche ?",
        answers = {"Frostmourne", "Ashbringer", "Doomhammer", "Gorehowl"},
        correct = 1,
        explanation = "Frostmourne est l’épée runique du Roi-Liche."
    }, {
        id = "wow2_0021",
        question = "Quel est le nom de la monture emblématique d’Arthas ?",
        answers = {"Invincible", "Aile-du-Vide", "Sabre-de-givre", "Destrier de l’aube"},
        correct = 1,
        explanation = "Invincible est le cheval d’Arthas."
    }, {
        id = "wow2_0022",
        question = "Quel est le nom de l’arbre-monde de Darnassus ?",
        answers = {"Teldrassil", "Nordrassil", "Vordrassil", "Shaladrassil"},
        correct = 1,
        explanation = "Darnassus se trouvait sur Teldrassil."
    }, {
        id = "wow2_0023",
        question = "Quel est le nom du puits d’énergie originel lié à l’ancien Kalimdor ?",
        answers = {"Puits d’Éternité", "Puits de Soleil", "Puits de Lune", "Puits du Néant"},
        correct = 1,
        explanation = "Le Puits d’Éternité est la source arcanique originelle."
    }, {
        id = "wow2_0024",
        question = "Quel est le nom du puits d’énergie des Elfes de Sang ?",
        answers = {"Puits de Soleil", "Puits d’Éternité", "Puits de Lune", "Puits d’Ombre"},
        correct = 1,
        explanation = "Le Puits de Soleil est lié à Quel’Thalas."
    }, {
        id = "wow2_0025",
        question = "Qui a refondé la Horde moderne (Warcraft III) ?",
        answers = {"Thrall", "Gul’dan", "Garrosh", "Orgrim"},
        correct = 1,
        explanation = "Thrall (Go’el) fonde la Horde moderne."
    }, {
        id = "wow2_0026",
        question = "Quel démon est lié au sang démoniaque bu par les orcs (corruption) ?",
        answers = {"Mannoroth", "Kil’jaeden", "Archimonde", "Magtheridon"},
        correct = 1,
        explanation = "Le sang de Mannoroth a corrompu les orcs."
    }, {
        id = "wow2_0027",
        question = "Quel est le nom du portail reliant Azeroth à l’Outreterre ?",
        answers = {"Porte des Ténèbres", "Portail d’Elune", "Faille du Néant", "Passage du Temps"},
        correct = 1,
        explanation = "La Porte des Ténèbres est dans les Terres Foudroyées."
    }, {
        id = "wow2_0028",
        question = "Quel groupe de mages dirige Dalaran ?",
        answers = {"Kirin Tor", "Sha’tar", "Croisade d’Argent", "Lame d’Ébène"},
        correct = 1,
        explanation = "Les Kirin Tor gouvernent Dalaran."
    }, {
        id = "wow2_0029",
        question = "Quel ordre paladin historique est connu comme le plus célèbre ?",
        answers = {"La Main d’Argent", "La Croisade d’Argent", "Les Gardiens de Tirisfal",
                   "Le Marteau du Crépuscule"},
        correct = 1,
        explanation = "La Main d’Argent est l’ordre paladin historique."
    }, {
        id = "wow2_0030",
        question = "Quel est le nom du chef worgen de Gilnéas ?",
        answers = {"Genn Grisetête", "Darius Crowley", "Arugal", "Liam Grisetête"},
        correct = 1,
        explanation = "Genn Greymane dirige Gilnéas."
    }, {
        id = "wow2_0031",
        question = "Qui commande la Lame d’Ébène à WotLK ?",
        answers = {"Darion Mograine", "Bolvar Fordragon", "Thassarian", "Koltira"},
        correct = 1,
        explanation = "Darion Mograine mène la Lame d’Ébène."
    }, {
        id = "wow2_0032",
        question = "Quel est le nom du roi nain emblématique de Forgefer ?",
        answers = {"Magni Barbe-de-Bronze", "Brann Barbe-de-Bronze", "Muradin Barbe-de-Bronze", "Dagran Thaurissan"},
        correct = 1,
        explanation = "Magni est le roi emblématique de Forgefer."
    }, {
        id = "wow2_0033",
        question = "Quel est le nom du chef tauren succédant à Cairne ?",
        answers = {"Baine Sabot-de-Sang", "Hamuul Totem-Runique", "Mayla Haut-Roc", "Eitrigg"},
        correct = 1,
        explanation = "Baine succède à Cairne."
    }, {
        id = "wow2_0034",
        question = "Quel personnage est associé à la chute de Stratholme (nathrezim) ?",
        answers = {"Mal’Ganis", "Tichondrius", "Varimathras", "Mephistroth"},
        correct = 1,
        explanation = "Mal’Ganis manipule Arthas lors de Stratholme."
    }, {
        id = "wow2_0035",
        question = "Quel est le nom du chef des Réprouvés pendant longtemps ?",
        answers = {"Sylvanas", "Calia", "Nathanos", "Putress"},
        correct = 1,
        explanation = "Sylvanas est la Banshee Queen."
    }, {
        id = "wow2_0036",
        question = "Quel est le nom de la ville capitale des Elfes de Sang ?",
        answers = {"Lune-d’Argent", "Darnassus", "Exodar", "Hurlevent"},
        correct = 1,
        explanation = "Silvermoon (Lune-d’Argent) est la capitale des Sin’dorei."
    }, {
        id = "wow2_0037",
        question = "Quel est le nom de la capitale taurène ?",
        answers = {"Pitons-du-Tonnerre", "Orgrimmar", "Fossoyeuse", "Lune-d’Argent"},
        correct = 1,
        explanation = "Thunder Bluff est la capitale taurène."
    }, {
        id = "wow2_0038",
        question = "Quel est le nom de la capitale des Draeneï sur Azeroth ?",
        answers = {"Exodar", "Shattrath", "Karabor", "Dalaran"},
        correct = 1,
        explanation = "L’Exodar est la capitale draeneï (TBC)."
    }, {
        id = "wow2_0039",
        question = "Quel groupe extrémiste est lié au culte du Crépuscule ?",
        answers = {"Marteau du Crépuscule", "Kirin Tor", "Croisade d’Argent", "Main d’Argent"},
        correct = 1,
        explanation = "Le Twilight’s Hammer est le culte du Crépuscule."
    }, {
        id = "wow2_0040",
        question = "Quel est le nom du raid lié au combat contre Deathwing (Cataclysm) ?",
        answers = {"Âme des Dragons", "Cœur du Magma", "Terres de Feu", "Bastion du Crépuscule"},
        correct = 1,
        explanation = "Dragon Soul met en scène le combat final contre Deathwing."
    }, {
        id = "wow2_0041",
        question = "Dans quelle zone se trouve Baie-du-Butin ?",
        answers = {"Vallée de Strangleronce", "Tanaris", "Désolace", "Mulgore"},
        correct = 1,
        explanation = "Booty Bay est en Strangleronce."
    }, {
        id = "wow2_0042",
        question = "Dans quelle zone se trouve la Porte des Ténèbres ?",
        answers = {"Terres Foudroyées", "Marais des Chagrins", "Steppes Ardentes", "Les Paluns"},
        correct = 1,
        explanation = "La Porte des Ténèbres est dans les Terres Foudroyées."
    }, {
        id = "wow2_0043",
        question = "Quelle zone est la zone de départ des humains (Vanilla) ?",
        answers = {"Forêt d’Elwynn", "Marche de l’Ouest", "Les Carmines", "Bois de la Pénombre"},
        correct = 1,
        explanation = "Les humains commencent à Elwynn."
    }, {
        id = "wow2_0044",
        question = "Quelle zone est la zone de départ des orcs/trolls (Vanilla) ?",
        answers = {"Durotar", "Les Tarides", "Mulgore", "Azshara"},
        correct = 1,
        explanation = "Les orcs/trolls commencent à Durotar."
    }, {
        id = "wow2_0045",
        question = "Quelle zone est la zone de départ des taurens (Vanilla) ?",
        answers = {"Mulgore", "Durotar", "Les Tarides", "Féralas"},
        correct = 1,
        explanation = "Les taurens commencent à Mulgore."
    }, {
        id = "wow2_0046",
        question = "Quelle zone est la zone de départ des Elfes de la Nuit (Vanilla) ?",
        answers = {"Teldrassil", "Sombrivage", "Féralas", "Azshara"},
        correct = 1,
        explanation = "Les elfes de la nuit commencent à Teldrassil."
    }, {
        id = "wow2_0047",
        question = "Dans quelle zone se trouve Forgefer ?",
        answers = {"Dun Morogh", "Loch Modan", "Arathi", "Les Hinterlands"},
        correct = 1,
        explanation = "Ironforge est à Dun Morogh."
    }, {
        id = "wow2_0048",
        question = "Dans quelle zone se trouve Karazhan ?",
        answers = {"Défilé de Deuillevent", "Bois de la Pénombre", "Les Carmines", "Marais des Chagrins"},
        correct = 1,
        explanation = "Karazhan est dans Deadwind Pass."
    }, {
        id = "wow2_0049",
        question = "Dans quelle zone se trouve le Cratère d’Un’Goro ?",
        answers = {"Kalimdor", "Royaumes de l’Est", "Norfendre", "Pandarie"},
        correct = 1,
        explanation = "Un’Goro est à Kalimdor."
    }, {
        id = "wow2_0050",
        question = "Quelle zone est associée à Silithus et aux silithides ?",
        answers = {"Silithus", "Tanaris", "Uldum", "Désolace"},
        correct = 1,
        explanation = "Silithus est liée aux silithides et Ahn’Qiraj."
    }, {
        id = "wow2_0051",
        question = "Dans quelle zone se trouve Gadgetzan ?",
        answers = {"Tanaris", "Féralas", "Les Tarides", "Silithus"},
        correct = 1,
        explanation = "Gadgetzan est à Tanaris."
    }, {
        id = "wow2_0052",
        question = "Où se trouve le Monastère Écarlate ?",
        answers = {"Clairières de Tirisfal", "Bois de la Pénombre", "Les Carmines", "Serres-Rocheuses"},
        correct = 1,
        explanation = "Scarlet Monastery est à Tirisfal."
    }, {
        id = "wow2_0053",
        question = "Quelle zone contient le Temple englouti (Atal’Hakkar) ?",
        answers = {"Marais des Chagrins", "Les Paluns", "Marche de l’Ouest", "Sombrivage"},
        correct = 1,
        explanation = "Le Temple englouti est au Marais des Chagrins."
    }, {
        id = "wow2_0054",
        question = "Quel massif contient BRD/BWL et plusieurs instances mythiques de Vanilla ?",
        answers = {"Mont Rochenoire", "Mont Hyjal", "Couronne de Glace", "Montagne de la Panthère"},
        correct = 1,
        explanation = "Blackrock Mountain est le hub BRD/BWL."
    }, {
        id = "wow2_0055",
        question = "Quelle zone de Norfendre est liée au Tournoi d’Argent ?",
        answers = {"Couronne de Glace", "Zul’Drak", "Grisonnes", "Désolation des dragons"},
        correct = 1,
        explanation = "Le Tournoi d’Argent est en Couronne de Glace."
    }, {
        id = "wow2_0056",
        question = "Quelle zone de Norfendre abrite le Nexus ?",
        answers = {"Toundra Boréenne", "Fjord Hurlant", "Zul’Drak", "Pics Foudroyés"},
        correct = 1,
        explanation = "Le Nexus est en Toundra Boréenne."
    }, {
        id = "wow2_0057",
        question = "Quelle zone de Norfendre contient la Désolation des dragons ?",
        answers = {"Norfendre", "Kalimdor", "Royaumes de l’Est", "Pandarie"},
        correct = 1,
        explanation = "Dragonblight est à Norfendre."
    }, {
        id = "wow2_0058",
        question = "Quelle zone est le 'cœur' des elfes de sang au départ TBC ?",
        answers = {"Bois des Chants éternels", "Terres Fantômes", "Quel’Danas", "Hinterlands"},
        correct = 1,
        explanation = "Eversong Woods est la zone de départ BE."
    }, {
        id = "wow2_0059",
        question = "Quelle zone est la zone de départ draeneï au départ TBC ?",
        answers = {"Île de Brume-azur", "Péninsule des Flammes infernales", "Nagrand", "Terokkar"},
        correct = 1,
        explanation = "Azuremyst Isle est la zone de départ draeneï."
    }, {
        id = "wow2_0060",
        question = "Quelle zone est connue pour les pirates de la Voile sanglante ?",
        answers = {"Vallée de Strangleronce", "Dun Morogh", "Mulgore", "Zul’Drak"},
        correct = 1,
        explanation = "Les pirates de Strangleronce sont un classique de Booty Bay."
    }, {
        id = "wow2_0081",
        question = "Quel donjon est situé sous Orgrimmar (Vanilla) ?",
        answers = {"Gouffre de Ragefeu", "Les Mortemines", "Gnomeregan", "Hache-Tripes"},
        correct = 1,
        explanation = "Ragefire Chasm est à Orgrimmar."
    }, {
        id = "wow2_0082",
        question = "Quel donjon est un immense complexe nain sombrefer sous Blackrock Mountain ?",
        answers = {"Profondeurs de Rochenoire", "Sommet de Rochenoire", "Stratholme", "Scholomance"},
        correct = 1,
        explanation = "BRD est le grand donjon sombrefer."
    }, {
        id = "wow2_0083",
        question = "Quel donjon classique est une citadelle en ruines infestée par le Fléau (Vanilla) ?",
        answers = {"Stratholme", "Zul’Farrak", "Maraudon", "Gnomeregan"},
        correct = 1,
        explanation = "Stratholme est une ville en ruines liée au Fléau."
    }, {
        id = "wow2_0084",
        question = "Quel donjon classique est associé aux ogres à Féralas ?",
        answers = {"Hache-Tripes", "BRD", "Scholomance", "Uldaman"},
        correct = 1,
        explanation = "Dire Maul (Hache-Tripes) est à Féralas."
    }, {
        id = "wow2_0085",
        question = "Quel raid TBC a Illidan comme boss final ?",
        answers = {"Temple Noir", "Karazhan", "Hyjal", "SSC"},
        correct = 1,
        explanation = "Illidan est le boss final du Temple Noir."
    }, {
        id = "wow2_0086",
        question = "Quel raid TBC a Kil’jaeden comme boss final ?",
        answers = {"Plateau du Puits de Soleil", "Temple Noir", "Hyjal", "Donjon de la Tempête"},
        correct = 1,
        explanation = "Kil’jaeden est le final de Sunwell."
    }, {
        id = "wow2_0087",
        question = "Quel raid WotLK se termine par le Roi-Liche ?",
        answers = {"Citadelle de la Couronne de Glace", "Ulduar", "Naxxramas", "Sanctum Rubis"},
        correct = 1,
        explanation = "Le Roi-Liche est affronté à ICC."
    }, {
        id = "wow2_0088",
        question = "Quel raid WotLK se déroule dans un colisée et se termine sur Anub’arak ?",
        answers = {"Épreuve du croisé", "Ulduar", "Sanctum Obsidien", "Naxxramas"},
        correct = 1,
        explanation = "ToC se termine sur Anub’arak."
    }, {
        id = "wow2_0089",
        question = "Quel raid WotLK a Malygos comme boss ?",
        answers = {"L’Œil de l’éternité", "Sanctum Rubis", "Naxxramas", "Ulduar"},
        correct = 1,
        explanation = "Malygos est à l’Œil de l’éternité."
    }, {
        id = "wow2_0090",
        question = "Quel raid WotLK a Sartharion comme boss ?",
        answers = {"Sanctum Obsidien", "Sanctum Rubis", "Naxxramas", "Ulduar"},
        correct = 1,
        explanation = "Sartharion est au Sanctum Obsidien."
    }, {
        id = "wow2_0121",
        question = "Quelle classe peut poser une 'Pierre de soins' ?",
        answers = {"Démoniste", "Mage", "Prêtre", "Chaman"},
        correct = 1,
        explanation = "La Healthstone est créée par le Démoniste."
    }, {
        id = "wow2_0122",
        question = "Quelle classe a accès à la 'Métamorphose' (Polymorph) ?",
        answers = {"Mage", "Druide", "Prêtre", "Chaman"},
        correct = 1,
        explanation = "Polymorph est un sort iconique du Mage."
    }, {
        id = "wow2_0123",
        question = "Quelle classe possède la 'Furtivité' de manière emblématique ?",
        answers = {"Voleur", "Guerrier", "Paladin", "Chaman"},
        correct = 1,
        explanation = "La Furtivité est la signature du Voleur."
    }, {
        id = "wow2_0124",
        question = "Quelle classe peut ressusciter en combat avec 'Renaissance' ?",
        answers = {"Druide", "Prêtre", "Paladin", "Chaman"},
        correct = 1,
        explanation = "Renaissance est le battle rez du Druide."
    }, {
        id = "wow2_0125",
        question = "Quelle classe peut faire 'Feindre la mort' ?",
        answers = {"Chasseur", "Voleur", "Moine", "Démoniste"},
        correct = 1,
        explanation = "Feign Death est un outil du Chasseur."
    }, {
        id = "wow2_0126",
        question = "Quelle classe utilise historiquement des totems ?",
        answers = {"Chaman", "Prêtre", "Démoniste", "Chasseur"},
        correct = 1,
        explanation = "Les totems sont iconiques du Chaman."
    }, {
        id = "wow2_0127",
        question = "Quelle classe introduite à WotLK utilise la Puissance runique ?",
        answers = {"Chevalier de la mort", "Moine", "Démoniste", "Chasseur de démons"},
        correct = 1,
        explanation = "Le DK utilise runes et puissance runique."
    }, {
        id = "wow2_0128",
        question = "Quel sort est surnommé 'la bulle' (invulnérabilité) ?",
        answers = {"Bouclier divin", "Renaissance", "Ankh", "Métamorphose"},
        correct = 1,
        explanation = "Bouclier divin est la bulle du Paladin."
    }, {
        id = "wow2_0129",
        question = "Quelle classe est la plus associée aux portails de villes ?",
        answers = {"Mage", "Démoniste", "Prêtre", "Druide"},
        correct = 1,
        explanation = "Le Mage ouvre des portails vers les capitales."
    }, {
        id = "wow2_0130",
        question = "Quelle classe peut invoquer un rituel d’invocation (summon) ?",
        answers = {"Démoniste", "Mage", "Chasseur", "Druide"},
        correct = 1,
        explanation = "Le Démoniste a les portails d’invocation."
    }, {
        id = "wow2_0161",
        question = "Quel métier fabrique potions et flacons ?",
        answers = {"Alchimie", "Enchantement", "Forge", "Couture"},
        correct = 1,
        explanation = "Alchimie = potions/élixirs/flacons."
    }, {
        id = "wow2_0162",
        question = "Quel métier permet de désenchanter des objets ?",
        answers = {"Enchantement", "Joaillerie", "Ingénierie", "Alchimie"},
        correct = 1,
        explanation = "Seul l’Enchantement permet de désenchanter."
    }, {
        id = "wow2_0163",
        question = "Quel métier récolte des plantes ?",
        answers = {"Herboristerie", "Minage", "Dépeçage", "Cuisine"},
        correct = 1,
        explanation = "Herboristerie récolte les plantes."
    }, {
        id = "wow2_0164",
        question = "Quel champ de bataille est un CTF (capture de drapeau) classique ?",
        answers = {"Goulet des Chanteguerres", "Bassin d’Arathi", "Vallée d’Alterac", "Île des Conquérants"},
        correct = 1,
        explanation = "WSG est un CTF emblématique."
    }, {
        id = "wow2_0165",
        question = "Quel champ de bataille est une grande bataille de faction avec PNJ (classique) ?",
        answers = {"Vallée d’Alterac", "Goulet des Chanteguerres", "Bassin d’Arathi", "Œil du cyclone"},
        correct = 1,
        explanation = "Alterac Valley est un BG massif."
    }, {
        id = "wow2_0166",
        question = "Quel raid classique est lié à Ragnaros ?",
        answers = {"Cœur du Magma", "BWL", "Zul’Gurub", "AQ40"},
        correct = 1,
        explanation = "Ragnaros est le boss final de Molten Core."
    }, {
        id = "wow2_0167",
        question = "Quel objet légendaire de Vanilla est 'Thunderfury' ?",
        answers = {"Une épée légendaire", "Un arc légendaire", "Un bâton légendaire", "Une dague légendaire"},
        correct = 1,
        explanation = "Thunderfury est une épée légendaire (tank iconique)."
    }, {
        id = "wow2_0168",
        question = "Quel est le nom du marteau légendaire lié à Thrall ?",
        answers = {"Doomhammer", "Sulfuras", "Ashbringer", "Frostmourne"},
        correct = 1,
        explanation = "Doomhammer est associé à Thrall et aux orcs."
    }, {
        id = "wow2_0169",
        question = "Quelle faction de WotLK est liée aux tuskarr (hommes morses) ?",
        answers = {"Kalu’aks", "Fils d’Hodir", "Kirin Tor", "Lame d’Ébène"},
        correct = 1,
        explanation = "Les Kalu’aks sont les tuskarr de Norfendre."
    }, {
        id = "wow2_0170",
        question = "Quelle faction de WotLK est connue pour ses enchantements d’épaules (réputation) ?",
        answers = {"Fils d’Hodir", "Kalu’aks", "Croisade d’Argent", "Accord du Repos du ver"},
        correct = 1,
        explanation = "Les Fils d’Hodir donnent des enchants d’épaules (historique)."
    }, {
        id = "wow2_0171",
        question = "Quel donjon WotLK est un fort vrykul dans le Fjord Hurlant ?",
        answers = {"Donjon d’Utgarde", "Le Nexus", "Azjol-Nérub", "Fort Pourpre"},
        correct = 1,
        explanation = "Utgarde Keep est en Howling Fjord."
    }, {
        id = "wow2_0172",
        question = "Quel donjon WotLK est une prison magique associée à Dalaran ?",
        answers = {"Le Fort Pourpre", "Salles de Foudre", "Gundrak", "Salles de Pierre"},
        correct = 1,
        explanation = "Violet Hold est proche de Dalaran."
    }, {
        id = "wow2_0173",
        question = "Quel donjon WotLK est lié aux nerubiens et à Anub’arak ?",
        answers = {"Azjol-Nérub", "Le Nexus", "Drak’Tharon", "Donjon d’Utgarde"},
        correct = 1,
        explanation = "Azjol-Nérub est un donjon nerubien."
    }, {
        id = "wow2_0174",
        question = "Quel raid WotLK est le plus associé à Yogg-Saron ?",
        answers = {"Ulduar", "Naxxramas", "ICC", "Sanctum Rubis"},
        correct = 1,
        explanation = "Yogg-Saron est affronté à Ulduar."
    }, {
        id = "wow2_0175",
        question = "Quel est le boss principal du Sanctum Rubis (WotLK) ?",
        answers = {"Halion", "Sartharion", "Malygos", "Sindragosa"},
        correct = 1,
        explanation = "Halion est le boss du Sanctum Rubis."
    }, {
        id = "wow2_0176",
        question = "Quel raid TBC est connu pour Dame Vashj ?",
        answers = {"Caverne du sanctuaire du Serpent", "Karazhan", "Temple Noir", "Hyjal"},
        correct = 1,
        explanation = "Lady Vashj est au SSC."
    }, {
        id = "wow2_0177",
        question = "Quel raid TBC est connu pour Archimonde (boss) ?",
        answers = {"Bataille du mont Hyjal", "Karazhan", "Temple Noir", "Donjon de la Tempête"},
        correct = 1,
        explanation = "Archimonde est affronté au Mont Hyjal (raid)."
    }, {
        id = "wow2_0178",
        question = "Quelle classe est historiquement liée aux 'Auras' ?",
        answers = {"Paladin", "Druide", "Mage", "Voleur"},
        correct = 1,
        explanation = "Les auras sont un marqueur historique du Paladin."
    }, {
        id = "wow2_0179",
        question = "Quel métier fabrique des gadgets, lunettes et bombes ?",
        answers = {"Ingénierie", "Couture", "Forge", "Calligraphie"},
        correct = 1,
        explanation = "Ingénierie est le métier gadgets/explosifs."
    }, {
        id = "wow2_0180",
        question = "Quel BG TBC mélange capture de drapeau et contrôle de points ?",
        answers = {"Œil du cyclone", "Goulet des Chanteguerres", "Bassin d’Arathi", "Vallée d’Alterac"},
        correct = 1,
        explanation = "Eye of the Storm mélange ces mécaniques."
    }, {
        id = "wow2_0181",
        question = "Quelle extension introduit la classe 'Chevalier de la mort' ?",
        answers = {"Wrath of the Lich King", "The Burning Crusade", "Cataclysm", "Mists of Pandaria"},
        correct = 1,
        explanation = "WotLK introduit le DK."
    }, {
        id = "wow2_0182",
        question = "Quelle extension introduit la race des Draeneï jouables ?",
        answers = {"The Burning Crusade", "Wrath of the Lich King", "Cataclysm", "Vanilla"},
        correct = 1,
        explanation = "TBC introduit Draeneï et Elfes de Sang jouables."
    }, {
        id = "wow2_0183",
        question = "Quelle extension introduit la zone de Norfendre ?",
        answers = {"Wrath of the Lich King", "The Burning Crusade", "Cataclysm", "Mists of Pandaria"},
        correct = 1,
        explanation = "Northrend arrive avec WotLK."
    }, {
        id = "wow2_0184",
        question = "Quel raid classique est lié à Onyxia ?",
        answers = {"Repaire d’Onyxia", "BWL", "Cœur du Magma", "Zul’Gurub"},
        correct = 1,
        explanation = "Le raid porte son nom : Onyxia’s Lair."
    }, {
        id = "wow2_0185",
        question = "Quel raid classique est lié à C’Thun ?",
        answers = {"Temple d’Ahn’Qiraj", "Zul’Gurub", "Naxxramas", "BWL"},
        correct = 1,
        explanation = "C’Thun est le boss final d’AQ40."
    }, {
        id = "wow2_0186",
        question = "Quel est le boss final des Terres de Feu (Cataclysm) ?",
        answers = {"Ragnaros", "Baleroc", "Alysrazor", "Shannox"},
        correct = 1,
        explanation = "Ragnaros est le boss final des Firelands."
    }, {
        id = "wow2_0187",
        question = "Quel raid MoP se termine sur Garrosh ?",
        answers = {"Siège d’Orgrimmar", "Caveaux Mogu’shan", "Cœur de la Peur", "Terrasse du Printemps éternel"},
        correct = 1,
        explanation = "SoO se termine sur Garrosh Hurlenfer."
    }, {
        id = "wow2_0188",
        question = "Quel est le boss final de l’Épreuve du croisé (ToC) ?",
        answers = {"Anub’arak", "Le Roi-Liche", "Halion", "Malygos"},
        correct = 1,
        explanation = "ToC conclut sur Anub’arak."
    }, {
        id = "wow2_0189",
        question = "Quelle zone est associée à la ville neutre de Shattrath ?",
        answers = {"Forêt de Terokkar", "Nagrand", "Péninsule des Flammes infernales", "Raz-de-Néant"},
        correct = 1,
        explanation = "Shattrath est située en Terokkar."
    }, {
        id = "wow2_0190",
        question = "Quelle zone d’Outreterre est le grand désert des orcs de Thrall (souvenir) et des ogres ?",
        answers = {"Nagrand", "Raz-de-Néant", "Lames-rasoir", "Marécage de Zangar"},
        correct = 1,
        explanation = "Nagrand est la zone emblématique des orcs draeneï."
    }, {
        id = "wow2_0191",
        question = "Quel donjon TBC est célèbre pour Kael’thas en version 5 joueurs ?",
        answers = {"Terrasse des Magistères", "Le Méchanar", "Cryptes Auchenaï", "Salles Brisées"},
        correct = 1,
        explanation = "Kael’thas apparaît en boss final à la Terrasse des Magistères."
    }, {
        id = "wow2_0192",
        question = "Quel est le boss principal du Cœur du Magma ?",
        answers = {"Ragnaros", "Nefarian", "Onyxia", "C’Thun"},
        correct = 1,
        explanation = "Ragnaros est le boss final de Molten Core."
    }, {
        id = "wow2_0193",
        question = "Quelle classe est la plus associée au sort 'Charge' ?",
        answers = {"Guerrier", "Paladin", "Moine", "Chasseur"},
        correct = 1,
        explanation = "Charge est un sort iconique du Guerrier."
    }, {
        id = "wow2_0194",
        question = "Quel métier est souvent associé à la fabrication de sacs (historiquement) ?",
        answers = {"Couture", "Forge", "Ingénierie", "Joaillerie"},
        correct = 1,
        explanation = "Couture fabrique des sacs en tissu."
    }, {
        id = "wow2_0195",
        question = "Quel BG Cataclysm est une variante CTF proche de WSG ?",
        answers = {"Pics-Jumeaux", "Bataille de Gilnéas", "Temple de Kotmogu", "Mines d’Éclargent"},
        correct = 1,
        explanation = "Twin Peaks est un CTF introduit à Cataclysm."
    }, {
        id = "wow2_0196",
        question = "Quel BG est connu pour le contrôle de bases (ressources) classique ?",
        answers = {"Bassin d’Arathi", "Goulet des Chanteguerres", "Vallée d’Alterac", "Île des Conquérants"},
        correct = 1,
        explanation = "Arathi Basin = contrôle de bases."
    }, {
        id = "wow2_0197",
        question = "Quel objet légendaire de WotLK provient d’ICC (2H) ?",
        answers = {"Shadowmourne", "Val’anyr", "Atiesh", "Sulfuras"},
        correct = 1,
        explanation = "Shadowmourne est la légendaire d’ICC."
    }, {
        id = "wow2_0198",
        question = "Quel objet légendaire soigneur provient d’Ulduar ?",
        answers = {"Val’anyr", "Shadowmourne", "Atiesh", "Thunderfury"},
        correct = 1,
        explanation = "Val’anyr est la légendaire soigneur d’Ulduar."
    }, {
        id = "wow2_0199",
        question = "Quelle faction est liée à Tirion Fordring à WotLK ?",
        answers = {"Croisade d’Argent", "Kirin Tor", "Lame d’Ébène", "Saccage-soleil"},
        correct = 1,
        explanation = "Tirion mène la Croisade d’Argent."
    }, {
        id = "wow2_0200",
        question = "Quelle faction DK est la plus associée à la lutte contre le Fléau ?",
        answers = {"Lame d’Ébène", "Main d’Argent", "Kalu’aks", "Fils d’Hodir"},
        correct = 1,
        explanation = "La Lame d’Ébène regroupe des DK libérés du Fléau."
    }};
   -- =========================
    -- Sécurité / utilitaires
    -- =========================

    local function SafeWipe(t)
        if wipe then
            wipe(t)
        else
            for k in pairs(t) do
                t[k] = nil
            end
        end
    end

    local function Clamp(n, minv, maxv)
        if n < minv then
            return minv
        end
        if n > maxv then
            return maxv
        end
        return n
    end

    -- =========================
    -- FUSION : on ajoute Q2 dans Q
    -- =========================
    for i = 1, #Q2 do
        table.insert(Q, Q2[i])
    end

    -- Optionnel mais pratique : exposer la liste
    WT.Questions.List = Q
    Questions.List = Q

        -- =========================
    -- Shuffle Bag (anti-répétition robuste)
    -- =========================
    Questions._bag = Questions._bag or {}
    Questions._bagPos = Questions._bagPos or 1

    local function BuildBag()
        SafeWipe(Questions._bag)
        for i = 1, #Q do
            Questions._bag[i] = i
        end

        -- Fisher-Yates
        for i = #Questions._bag, 2, -1 do
            local j = Random(1, i)
            Questions._bag[i], Questions._bag[j] = Questions._bag[j], Questions._bag[i]
        end

        Questions._bagPos = 1
    end

    function WT.Questions:ResetSession()
        SafeWipe(used)      -- on garde ton used pour debug/compat si besoin
        BuildBag()
    end

    -- initialise le bag au chargement
    BuildBag()

    -- =========================
    -- Marquage des questions déjà posées
    -- =========================
    local used = {}

    local function UsedCount(t)
        local c = 0
        for _ in pairs(t) do
            c = c + 1
        end
        return c
    end

 

    -- RNG local (fallback si math.randomseed n'existe pas)
    local Random = math.random
    local seeded = false

    local function EnsureSeeded()
        if seeded then
            return
        end
        seeded = true

        local server = (GetServerTime and GetServerTime()) or time()
        local frac = 0
        if GetTime then
            frac = math.floor((GetTime() * 1000000) % 1000000)
        end
        local seed = server + frac

        -- Si randomseed existe, on l'utilise
        if type(math.randomseed) == "function" then
            math.randomseed(seed)
            -- warmup
            math.random();
            math.random();
            math.random()
            Random = math.random
            return
        end

        -- Sinon (math.randomseed absent), on utilise un PRNG local déterministe seedé
        -- LCG classique (mod 2^31)
        local a, c, m = 1103515245, 12345, 2 ^ 31
        seed = seed % m

        Random = function(min, max)
            seed = (a * seed + c) % m
            local r = seed / m -- [0,1)

            if min == nil then
                return r
            end
            if max == nil then
                max = min
                min = 1
            end
            return math.floor(r * (max - min + 1)) + min
        end
    end

    local function ValidateQuestions(list)
        local seen = {}
        local duplicates = 0

        for i, q in ipairs(list) do
            if not q or not q.id then
                print("|cffff0000[WT]|r Question invalide à l'index " .. tostring(i) .. " (id manquant).")
            else
                local id = tostring(q.id)
                if seen[id] then
                    duplicates = duplicates + 1
                    print("|cffff0000[WT]|r ID dupliqué détecté: " .. id .. " (index " .. tostring(seen[id]) ..
                              " et " .. tostring(i) .. ")")
                else
                    seen[id] = i
                end
            end
        end

        if duplicates > 0 then
            print("|cffff0000[WT]|r Attention: " .. tostring(duplicates) ..
                      " IDs dupliqués. Corrige-les pour éviter des questions qui ne sortent jamais.")
        end
    end

    function WT.Questions:GetById(id)
        if not id then
            return nil
        end
        id = tostring(id)
        for _, q in ipairs(Q) do
            if q and tostring(q.id) == id then
                return q
            end
        end
        return nil
    end

    -- Seed fiable (serveur + fraction GetTime)
    EnsureSeeded()

    local function CloneQuestion(q)
        if not q then
            return nil
        end
        local copy = {}
        for k, v in pairs(q) do
            copy[k] = v
        end
        if q.answers then
            copy.answers = {}
            for i = 1, #q.answers do
                copy.answers[i] = q.answers[i]
            end
        end
        return copy
    end

    local function ShuffleAnswers(q)
        if not q or not q.answers or not q.correct then
            return
        end

        local correctIndex = tonumber(q.correct) or 1
        local answers = q.answers

        for i = #answers, 2, -1 do
            local j = Random(1, i)

            answers[i], answers[j] = answers[j], answers[i]

            if i == correctIndex then
                correctIndex = j
            elseif j == correctIndex then
                correctIndex = i
            end
        end

        q.correct = correctIndex
    end

        function WT.Questions:GetRandom()
        if #Q == 0 then
            return nil
        end

        -- si sac pas prêt
        if not Questions._bag or #Questions._bag ~= #Q or not Questions._bagPos then
            BuildBag()
        end

        -- sac vide -> on reconstruit (tu ne répètes qu’après avoir tout vu)
        if Questions._bagPos > #Questions._bag then
            BuildBag()
        end

        local idx = Questions._bag[Questions._bagPos]
        Questions._bagPos = Questions._bagPos + 1

        local base = Q[idx]
        if not base then
            -- fallback ultra sûr
            base = Q[1]
        end

        local q = CloneQuestion(base)
        q.correct = tonumber(q.correct) or 1
        ShuffleAnswers(q)

        -- optionnel: marquer used pour stats/logs
        if base and base.id then
            used[base.id] = true
        end

        return q
    end

    Questions._loaded = true

    print("|cff00ff00[WT]|r Questions OK: " .. tostring(#Q) .. " questions.")

    print("|cff00ff00[WT]|r Questions.lua chargé. GetRandom=" ..
              tostring(type(WT.Questions and WT.Questions.GetRandom)))

end, WT_Q_ERR)

if not ok then
    return
end


