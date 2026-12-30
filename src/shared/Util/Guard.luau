--!strict
-- Runs something whose failure must not stop what comes after it, such as the next player in a list, the
-- next round of a loop or the save when somebody leaves. A failure is reported with where it happened.

local Guard = {}

-- What reports a failure. The tests replace it.
Guard.report = function(message: string)
	warn(message)
end

-- Calls `run` with the rest of the arguments. Returns whether it got to the end. `run` may yield.
function Guard.call(name: string, run: (...any) -> ...any, ...: any): boolean
	return (
		xpcall(run, function(problem: any)
			Guard.report(`[Guard] {name}: {problem}\n{debug.traceback()}`)
		end, ...)
	)
end

return Guard
