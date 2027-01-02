.pragma library
// The hours ahead out of an Open-Meteo answer: [{at (ms), temp, code, day}], from the next full hour,
// a day of them. The answer's times are the place's own clock; `at` is the moment itself.
function ahead(body, now) {
    const h = body && body.hourly;
    if (!h || !Array.isArray(h.time))
        return [];
    const off = (Number(body.utc_offset_seconds) || 0) * 1000;
    return h.time.map((t, i) => ({
                "at": Date.parse(t + "Z") - off,
                "temp": (h.temperature_2m || [])[i],
                "code": (h.weather_code || [])[i],
                "day": (h.is_day || [])[i] !== 0
            })).filter(x => x.at > now && typeof x.temp === "number").slice(0, 24);
}
