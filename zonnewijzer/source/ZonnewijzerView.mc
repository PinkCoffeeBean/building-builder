import Toybox.Activity;
import Toybox.ActivityMonitor;
import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.SensorHistory;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.Weather;
import Toybox.WatchUi;

// Zonnewijzer – digitale wijzerplaat voor de Fenix 7S Pro Solar (240x240 MIP)
//
//   boven:   volgende zonsopkomst / -ondergang
//            datum
//   midden:  tijd (uren wit, minuten in accentkleur)
//   onder:   hartslag · Body Battery · stappen
//            batterij % · zonne-intensiteit %
//   rand:    links batterijboog, rechts stappendoel-boog
class ZonnewijzerView extends WatchUi.WatchFace {

    private const ACCENTS = [
        0xFF5500, // oranje
        0x00AAFF, // blauw
        0x55FF00, // groen
        0xFF0055, // rood
        0xAA55FF, // paars
        0xFFFF00  // geel
    ];

    private const COLOR_TRACK = 0x333333;
    private const COLOR_DIM = 0xAAAAAA;

    private var _cx as Number = 120;
    private var _cy as Number = 120;
    private var _r as Number = 120;

    function initialize() {
        WatchFace.initialize();
    }

    function onLayout(dc as Dc) as Void {
        _cx = dc.getWidth() / 2;
        _cy = dc.getHeight() / 2;
        _r = _cx < _cy ? _cx : _cy;
    }

    function onUpdate(dc as Dc) as Void {
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }
        var accent = getAccent();

        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        drawRings(dc, accent);
        drawSunEvent(dc, accent);
        drawDate(dc);
        drawTime(dc, accent);
        drawMetrics(dc);
        drawBottomRow(dc, accent);
    }

    // ---------------------------------------------------------------- data

    private function getAccent() as Number {
        var idx = Application.Properties.getValue("AccentColor");
        if (idx instanceof Number && idx >= 0 && idx < ACCENTS.size()) {
            return ACCENTS[idx] as Number;
        }
        return ACCENTS[0] as Number;
    }

    private function getHeartRate() as Number? {
        var info = Activity.getActivityInfo();
        if (info != null && info.currentHeartRate != null) {
            return info.currentHeartRate;
        }
        if (ActivityMonitor has :getHeartRateHistory) {
            var sample = ActivityMonitor.getHeartRateHistory(1, true).next();
            if (sample != null && sample.heartRate != null
                    && sample.heartRate != ActivityMonitor.INVALID_HR_SAMPLE) {
                return sample.heartRate;
            }
        }
        return null;
    }

    private function getBodyBattery() as Number? {
        if ((Toybox has :SensorHistory) && (SensorHistory has :getBodyBatteryHistory)) {
            var sample = SensorHistory.getBodyBatteryHistory({:period => 1}).next();
            if (sample != null && sample.data != null) {
                return sample.data.toNumber();
            }
        }
        return null;
    }

    // ------------------------------------------------------------- drawing

    private function drawRings(dc as Dc, accent as Number) as Void {
        var radius = _r - 5;
        dc.setPenWidth(6);

        // Achtergrondsporen
        dc.setColor(COLOR_TRACK, Graphics.COLOR_TRANSPARENT);
        dc.drawArc(_cx, _cy, radius, Graphics.ARC_CLOCKWISE, 230, 130);
        dc.drawArc(_cx, _cy, radius, Graphics.ARC_COUNTER_CLOCKWISE, 310, 50);

        // Batterij: links, van onder naar boven
        var battery = System.getSystemStats().battery;
        var bPct = clamp(battery / 100.0);
        if (bPct > 0.01) {
            var bColor = battery > 30 ? 0x55FF00 : (battery > 15 ? 0xFFAA00 : 0xFF0000);
            dc.setColor(bColor, Graphics.COLOR_TRANSPARENT);
            dc.drawArc(_cx, _cy, radius, Graphics.ARC_CLOCKWISE, 230, (230 - 100 * bPct).toNumber());
        }

        // Stappendoel: rechts, van onder naar boven
        var am = ActivityMonitor.getInfo();
        var steps = am.steps;
        var goal = am.stepGoal;
        if (steps != null && goal != null && goal > 0) {
            var sPct = clamp(steps.toFloat() / goal);
            if (sPct > 0.01) {
                dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
                var end = (310 + 100 * sPct).toNumber() % 360;
                dc.drawArc(_cx, _cy, radius, Graphics.ARC_COUNTER_CLOCKWISE, 310, end);
            }
        }
        dc.setPenWidth(1);
    }

    private function drawSunEvent(dc as Dc, accent as Number) as Void {
        if (!(Toybox has :Weather) || !(Weather has :getSunrise)) {
            return;
        }
        var cond = Weather.getCurrentConditions();
        if (cond == null || cond.observationLocationPosition == null) {
            return;
        }
        var loc = cond.observationLocationPosition;
        var now = Time.now();
        var rise = Weather.getSunrise(loc, now);
        var set = Weather.getSunset(loc, now);
        if (rise == null || set == null) {
            return;
        }

        var isRise = true;
        var moment = rise;
        if (now.value() >= rise.value()) {
            if (now.value() < set.value()) {
                isRise = false;
                moment = set;
            } else {
                var tomorrow = Weather.getSunrise(loc, now.add(new Time.Duration(Gregorian.SECONDS_PER_DAY)));
                if (tomorrow == null) {
                    return;
                }
                moment = tomorrow;
            }
        }

        var text = formatClock(Gregorian.info(moment, Time.FORMAT_SHORT));
        var font = Graphics.FONT_XTINY;
        var y = 24;
        var textW = dc.getTextWidthInPixels(text, font);
        var iconX = _cx - textW / 2 - 6;

        // Klein pijltje: omhoog = opkomst, omlaag = ondergang
        dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
        if (isRise) {
            dc.fillPolygon([[iconX - 5, y + 3], [iconX + 5, y + 3], [iconX, y - 4]]);
        } else {
            dc.fillPolygon([[iconX - 5, y - 3], [iconX + 5, y - 3], [iconX, y + 4]]);
        }
        dc.setColor(COLOR_DIM, Graphics.COLOR_TRANSPARENT);
        dc.drawText(iconX + 9, y, font, text, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    private function drawDate(dc as Dc) as Void {
        var info = Gregorian.info(Time.now(), Time.FORMAT_MEDIUM);
        var text = Lang.format("$1$ $2$ $3$", [
            (info.day_of_week as String).toUpper(),
            info.day,
            (info.month as String).toUpper()
        ]);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, 50, Graphics.FONT_TINY, text, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    private function drawTime(dc as Dc, accent as Number) as Void {
        var clock = System.getClockTime();
        var hour = clock.hour;
        var hourText;
        if (System.getDeviceSettings().is24Hour) {
            hourText = hour.format("%02d");
        } else {
            hour = hour % 12;
            hourText = (hour == 0 ? 12 : hour).toString();
        }
        var minText = clock.min.format("%02d");

        var font = Graphics.FONT_NUMBER_THAI_HOT;
        var gap = 14;
        var hw = dc.getTextWidthInPixels(hourText, font);
        var mw = dc.getTextWidthInPixels(minText, font);
        var x = _cx - (hw + gap + mw) / 2;
        var y = _cy - 12;
        var just = Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER;

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, font, hourText, just);

        // Dubbele punt als twee blokjes in de accentkleur
        var colonX = x + hw + gap / 2 - 3;
        dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(colonX, y - 14, 6, 6);
        dc.fillRectangle(colonX, y + 8, 6, 6);

        dc.drawText(x + hw + gap, y, font, minText, just);
    }

    private function drawMetrics(dc as Dc) as Void {
        var iconY = _cy + 34;
        var textY = _cy + 54;
        var spacing = 62;
        var font = Graphics.FONT_TINY;
        var just = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;

        // Hartslag
        var x = _cx - spacing;
        var hr = getHeartRate();
        drawHeart(dc, x, iconY);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, textY, font, hr != null ? hr.toString() : "--", just);

        // Body Battery
        x = _cx;
        var bb = getBodyBattery();
        drawBolt(dc, x, iconY);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, textY, font, bb != null ? bb.toString() : "--", just);

        // Stappen
        x = _cx + spacing;
        var steps = ActivityMonitor.getInfo().steps;
        drawSteps(dc, x, iconY);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, textY, font, steps != null ? steps.toString() : "--", just);
    }

    private function drawBottomRow(dc as Dc, accent as Number) as Void {
        var y = _cy + 82;
        var font = Graphics.FONT_XTINY;
        var just = Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER;
        var stats = System.getSystemStats();

        // Batterij %
        var bx = _cx - 52;
        drawBatteryIcon(dc, bx, y);
        dc.setColor(COLOR_DIM, Graphics.COLOR_TRANSPARENT);
        dc.drawText(bx + 12, y, font, stats.battery.toNumber().toString() + "%", just);

        // Zonne-intensiteit %
        var sx = _cx + 12;
        var solar = (stats has :solarIntensity) ? stats.solarIntensity : null;
        drawSun(dc, sx, y, accent);
        dc.setColor(COLOR_DIM, Graphics.COLOR_TRANSPARENT);
        dc.drawText(sx + 11, y, font, solar != null && solar >= 0 ? solar.toString() + "%" : "--", just);
    }

    // --------------------------------------------------------------- icons

    private function drawHeart(dc as Dc, x as Number, y as Number) as Void {
        dc.setColor(0xFF0055, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x - 3, y - 2, 4);
        dc.fillCircle(x + 3, y - 2, 4);
        dc.fillPolygon([[x - 7, y], [x + 7, y], [x, y + 7]]);
    }

    private function drawBolt(dc as Dc, x as Number, y as Number) as Void {
        dc.setColor(0x00AAFF, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([
            [x + 2, y - 8], [x - 5, y + 1], [x - 1, y + 1],
            [x - 2, y + 8], [x + 5, y - 1], [x + 1, y - 1]
        ]);
    }

    private function drawSteps(dc as Dc, x as Number, y as Number) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.fillEllipse(x - 4, y - 2, 3, 5);
        dc.fillEllipse(x + 4, y + 2, 3, 5);
    }

    private function drawBatteryIcon(dc as Dc, x as Number, y as Number) as Void {
        dc.setColor(COLOR_DIM, Graphics.COLOR_TRANSPARENT);
        dc.drawRectangle(x - 6, y - 4, 12, 8);
        dc.fillRectangle(x + 6, y - 2, 2, 4);
        dc.fillRectangle(x - 4, y - 2, 6, 4);
    }

    private function drawSun(dc as Dc, x as Number, y as Number, accent as Number) as Void {
        dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x, y, 3);
        dc.drawLine(x - 7, y, x - 4, y);
        dc.drawLine(x + 4, y, x + 7, y);
        dc.drawLine(x, y - 7, x, y - 4);
        dc.drawLine(x, y + 4, x, y + 7);
        dc.drawLine(x - 5, y - 5, x - 3, y - 3);
        dc.drawLine(x + 3, y + 3, x + 5, y + 5);
        dc.drawLine(x + 5, y - 5, x + 3, y - 3);
        dc.drawLine(x - 3, y + 3, x - 5, y + 5);
    }

    // ------------------------------------------------------------- helpers

    private function formatClock(info as Gregorian.Info) as String {
        var hour = info.hour as Number;
        if (!System.getDeviceSettings().is24Hour) {
            hour = hour % 12;
            if (hour == 0) {
                hour = 12;
            }
            return hour.toString() + ":" + (info.min as Number).format("%02d");
        }
        return hour.format("%02d") + ":" + (info.min as Number).format("%02d");
    }

    private function clamp(v as Float) as Float {
        if (v < 0.0) {
            return 0.0;
        }
        if (v > 1.0) {
            return 1.0;
        }
        return v;
    }
}
