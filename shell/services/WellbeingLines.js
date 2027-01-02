.pragma library

// The reminders' words (Wellbeing.text): [Russian, English], said in turn.
// %t: how long at the screen, %n and %g: glasses today and the goal.
const lines = {
    "eyes": [["Посмотрите в окно секунд двадцать — на что-нибудь далёкое.", "Look out the window for twenty seconds, at something far away."],
             ["Глазам пора отдохнуть: найдите самую дальнюю точку в комнате и посмотрите на неё.", "Time to rest your eyes: find the farthest spot in the room and look at it."],
             ["Поморгайте и посмотрите вдаль — экран никуда не денется.", "Blink a few times and look far away. The screen isn't going anywhere."]],
    "move": [["Вы сидите уже %t. Встаньте, потянитесь, пройдитесь.", "You've been sitting for %t. Stand up, stretch, walk around."],
             ["Пять минут без экрана: плечи вниз, спина прямо, походите по комнате.", "Five minutes without the screen: shoulders down, back straight, walk around."],
             ["%t без перерыва. Самое время размяться.", "%t without a break. A good time to stretch."]],
    "water": [["Стакан воды сейчас не помешает.", "A glass of water would do you good."],
              ["Пора попить. Сегодня уже %n из %g.", "Time for a drink. %n of %g glasses today."]],
    "limit": [["Сегодня вы за компьютером уже %t — это ваш лимит. Может, на сегодня хватит?", "You've been at the computer for %t today, and that's your limit. Maybe that's enough for today?"]],
    "limitAgain": [["Прошло ещё пятнадцать минут. За сегодня набралось %t.", "Another fifteen minutes have passed. That makes %t today."]]
};

// The second counter's history (the adapter kept one of its own in screentime.json till 1.2: a day
// -> {app id: seconds}) for the days this one has nothing of. true: something was taken over
function merge(days, old) {
    let took = false;
    for (const day in old || {}) {
        if (!/^\d{4}-\d\d-\d\d$/.test(day) || days[day] && days[day].s > 0)
            continue;
        const apps = {};
        let s = 0;
        for (const app in old[day])
            if (old[day][app] > 0) {
                apps[app] = old[day][app];
                s += old[day][app];
            }
        if (!s)
            continue;
        days[day] = Object.assign({ "h": [] }, days[day], { "s": Math.min(86400, s), "apps": apps });
        took = true;
    }
    return took;
}
