// GNOME 46 hard-codes 3 fingers for its touchpad swipes (swipeTracker.js:
// `GESTURE_FINGER_COUNT = 3`). The only place in the shell that reads the
// finger count is that check, so swapping 3 and 4 in the reported count moves
// every swipe gesture to 4 fingers and makes the shell ignore 3-finger swipes,
// including swipe trackers created after this extension is enabled.
import Clutter from 'gi://Clutter';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';

export default class FourFingerGestures extends Extension {
    enable() {
        const proto = Clutter.Event.prototype;
        const original = proto.get_touchpad_gesture_finger_count;
        this._original = original;
        proto.get_touchpad_gesture_finger_count = function () {
            const count = original.call(this);
            if (count === 4)
                return 3;
            if (count === 3)
                return 4;
            return count;
        };
    }

    disable() {
        Clutter.Event.prototype.get_touchpad_gesture_finger_count = this._original;
        this._original = null;
    }
}
