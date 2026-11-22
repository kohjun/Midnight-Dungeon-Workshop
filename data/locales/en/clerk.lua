-- data/locales/en/clerk.lua — lines of Elina, the guild receptionist (counts must match data/guild_clerk.lua lines)
-- Placeholders: {address} · {day} today · {max} contract days · {days} days until upkeep · {amount} gold

return {
    clerk = {
        name = "Elina",
        nameplate = "Elina · Guild Receptionist",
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
        tab_quests = {
            "Today's requests. You can take only one a day, so choose carefully.",
            "When you finish a request, collect your reward right here.",
            "Miss a deadline and there's a fine. Pick one you can handle.",
        },
        tab_shop = {
            "Supplies always cost the same. The guild's ledger is honest.",
            "Grab UV batteries and purifying water before you run dry.",
            "Only one tempering stone is released per day. Use it well.",
        },
        tab_upgrades = {
            "Workshop blueprints. Open one branch at a time and new paths will appear.",
            "Finish the earlier upgrade and the next blueprint is revealed. Guild rules.",
            "Which way to grow is your call, {address}. I'll be cheering!",
        },
        hover_quest = {
            "Read the conditions on this one carefully.",
            "Nice reward, right? Just keep to the deadline.",
            "I think this one suits you, {address}.",
        },
        hover_shop = {
            "Looking for this? I'll fetch it right away.",
            "Buy only what you need. The rest is just weight.",
            "This one has been selling fast this week.",
        },
        hover_node = {
            "This upgrade will be a big help to the workshop.",
            "Quite a lot of work on this blueprint. Worth it, though.",
            "Finish this and I'll show you the next blueprint.",
        },
        hover_locked = {
            "That's still a secret. Finish the earlier upgrade first.",
            "A sealed blueprint. Even the guild hands them out step by step.",
        },
        hover_claim = {
            "All done! Your reward is right here.",
            "Great work. Come and take it!",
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
        thanks_upgrade = {
            "Upgrade complete! The workshop feels sturdier already.",
            "A new blueprint just opened. Want to take a look?",
            "The engineers are thrilled. Thank you!",
            "Your workshop is getting wonderful, {address}.",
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
            "You already chose today's request. New ones arrive tomorrow morning.",
            "Only one request a day. Don't overdo it!",
            "The rest go to someone else tomorrow. A shame, but rules are rules.",
        },
        sorry_full = {
            "You already have two requests in progress. Finish one first.",
            "Your hands are full. Wrap up the current jobs first.",
        },
        sorry_night = {
            "No business at night, I'm afraid. Please come back in the morning.",
            "The counter is closed while the portal stirs. Stay safe!",
        },
    },
}
