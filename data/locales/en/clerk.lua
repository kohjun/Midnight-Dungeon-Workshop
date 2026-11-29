-- data/locales/en/clerk.lua — lines of Elina, the guild receptionist (counts must match data/guild_clerk.lua lines)
-- Placeholders: {address} · {day} today · {max} contract days · {days} days until upkeep · {amount} gold

return {
    clerk = {
        name = "Elina",
        nameplate = "Elina | Guild Receptionist",
        greet_first = {
            "Welcome, {address}! This is the front desk of the Dungeon Wardens' Guild of Graven. Ask me anything.",
            "You took over your master's workshop? I'll look after you — leave the paperwork to me.",
        },
        greet_morning = {
            "Good morning, {address}. You made it through the night — what a relief.",
            "Day {day} already. The guild has your back again today.",
            "I could hear the portal all the way from here last night… you're not hurt, are you?",
            "Have a cup of tea before you go. I've sorted today's requests for you.",
        },
        greet_night = {
            "Still out this late? Please don't push yourself, {address}.",
            "At night I only take notes. Come back in the morning for business.",
        },
        greet_upkeep = {
            "Ward upkeep is due in {days} day(s) — {amount} G. You'll sleep better if it's ready.",
            "Collection day is close. Selling a few display pieces could help if you're short.",
            "Consider this a whisper before the collector comes: {amount} G, don't forget!",
        },
        greet_low_gold = {
            "Money's tight lately, isn't it? Let's start with a small request.",
            "It's alright, {address}. Everyone struggles at first. A guild job will help.",
            "When your purse is light, buy supplies before big upgrades.",
        },
        greet_portal = {
            "You're going into the portal tonight…? Promise me you'll come back.",
            "Expedition day. Check your gear's durability first — please.",
        },
        greet_pick = {
            "New requests are in! Please pick one of the three.",
            "It's refresh day, {address}. You need to take one request.",
            "Guild rules: one request must be taken today. Take your time!",
        },
        pick_required = {
            "Not yet! Pick a request and I'll open the door.",
            "Just choose one card and you're free to go.",
            "No leaving empty-handed on refresh day. One request, please!",
        },
        tab_quests = {
            "This batch of requests changes every 3 days, and you can take only one, so choose carefully.",
            "When you finish a request, collect your reward right here.",
            "Miss a deadline and there's a fine. Pick one you can handle.",
        },
        tab_auction = {
            "One auction a day. Forty seconds.",
            "Good lots vanish fast. Hurry, {address}.",
        },
        tab_shop = {
            "Buy the same supply twice in a day and the price climbs. It goes back to the ledger every morning.",
            "Grab UV batteries and purifying water before you run dry.",
            "Only one tempering stone is released per day. Use it well.",
        },
        pick_uv_pack = {
            "A concentrated UV battery pack. Keeps your lens lit for a long sweep.",
            "Essential for catching forged seals. Shall I set one aside?",
        },
        pick_water_barrel = {
            "A barrel of blessed water, fresh from the temple well.",
            "Grimy relics drink a lot of water. Keep plenty on hand.",
        },
        pick_repair_kit = {
            "A wall repair kit. It fills the cracks in your ward stones.",
            "Rough night? Shore up the wall with this first.",
        },
        pick_tempering_stone = {
            "Only one tempering stone a day. You need it from +2 on.",
            "Planning a big gamble at the forge? Then you need this whetstone.",
        },
        pick_quest = {
            "Read the conditions on this one carefully.",
            "Nice reward, right? Just keep to the deadline.",
            "I think this one suits you, {address}.",
        },
        thanks_buy = {
            "Thank you! Drop by anytime.",
            "Good choice, {address}!",
            "All wrapped up. Use it carefully!",
            "You've warmed up today's ledger. Thanks!",
        },
        thanks_accept = {
            "Request registered! Come back safe.",
            "I'm counting on you, {address}. You can do it!",
            "Stamped and sealed! Please keep to the deadline.",
            "Officially filed under the guild's name. I'm looking forward to it!",
        },
        thanks_reward = {
            "As expected of you, {address}! Here's the promised reward.",
            "The guild is truly grateful. Please accept this!",
            "Flawless work. I'll count on you next time too.",
            "People like you are why Graven still stands.",
        },
        thanks_deliver = {
            "Goods checked. Very tidy!",
            "Delivered! Press collect reward.",
            "Even the guildmaster would praise this.",
        },
        sorry_gold = {
            "Oh, you're a little short on gold… come back another time.",
            "It's fine. Gold can be saved. I'll be waiting.",
            "No credit, I'm afraid — guild rules. Sorry.",
        },
        sorry_closed = {
            "You already picked this round's request. New ones arrive every 3 days.",
            "Only one request per refresh. Don't overdo it!",
            "The rest go to someone else. See you at the next refresh!",
        },
        sorry_full = {
            "You already have two requests in progress. Finish one first.",
            "Your hands are full. Wrap up the current jobs first.",
        },
        sorry_night = {
            "No business at night, I'm afraid. Please come back in the morning.",
            "The counter is closed while the portal stirs. Stay safe!",
        },
        unlock_guild = {
            "Welcome, {address}! The guild counter is open from today. Restock UV batteries and water in the shop, and please pick one of the three requests.",
        },
        unlock_workshop = {
            "I've opened the hero's gear and the workshop blueprint for you, {address}! Guests bringing armor will start dropping by too.",
        },
    },
}
