package go.os.signal;

// No OS signals reach a program here: the loop that waits on the runtime's
// signal queue returns, and no signal is ignored.
function _loop() {}

function _signal_ignored(_0) {
	return false;
}
