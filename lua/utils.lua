-- STRING UTILITIES

-- STRING UTILITIES

---Checks whether `sub` occurs literally anywhere in the string.
---@param self string String to search.
---@param sub string Literal substring to find.
---@return boolean `true` when the substring is present.
function string:contains(sub)
    return self:find(sub, 1, true) ~= nil
end

---Checks whether the string begins with `start`.
---@param self string String to check.
---@param start string Prefix to look for.
---@return boolean `true` when the string starts with the prefix.
function string:startswith(start)
    return self:sub(1, #start) == start
end

---Checks whether the string ends with `ending`.
---@param self string String to check.
---@param ending string Suffix to look for; an empty suffix always matches.
---@return boolean `true` when the string ends with the suffix.
function string:endswith(ending)
    return ending == "" or self:sub(-#ending) == ending
end

---Replaces every literal occurrence of `old` with `new`.
---@param self string String to search; the original value is unchanged.
---@param old string Literal substring to replace.
---@param new string Replacement text.
---@return string A new string with the replacements applied.
function string:replace(old, new)
    local s = self
    local search_start_idx = 1

    while true do
        local start_idx, end_idx = s:find(old, search_start_idx, true)
        if (not start_idx) then
            break
        end

        local postfix = s:sub(end_idx + 1)
        s = s:sub(1, (start_idx - 1)) .. new .. postfix

        search_start_idx = -1 * postfix:len()
    end

    return s
end

---Inserts text before the character at the given one-based position.
---@param self string String to insert into; the original value is unchanged.
---@param pos integer One-based insertion position; `#self + 1` appends.
---@param text string Text to insert.
---@return string A new string with `text` inserted.
function string:insert(pos, text)
    return self:sub(1, pos - 1) .. text .. self:sub(pos)
end

---Finds the last literal occurrence of `substr` in the string.
---@param self string String to search.
---@param substr string Literal substring to find.
---@return integer? start One-based start index of the last match, or nil if absent.
---@return integer? finish One-based end index of the last match, or nil if absent.
function string:rfind(substr)
    if self == nil then return nil end
    local last_start, last_end
    local start = 1

    while true do
        ---@diagnostic disable-next-line: param-type-mismatch
        local s, e = self:find(substr, start, true)
        if not s then break end

        last_start, last_end = s, e
        start = s + 1
    end

    return last_start, last_end
end





-- TABLE UTILITIES

--[[

Lua tables are associative arrays: they map keys to values. Keys can be almost any Lua value except `nil` and NaN; values can be any type except `nil`. Because of that, a table can fill several roles: [Lua 5.4 Reference Manual](https://www.lua.org/manual/5.4/manual.html#2.1)
  
  - **Array or sequence** — integer keys, usually starting at 1: `{ "a", "b", "c" }`.
  - **List or stack** — ordered values, often manipulated with `table.insert` and `table.remove`.
  - **Queue or deque** — values inserted and removed at one or both ends.
  - **Record or struct** — named fields, such as `{ name = "Ada", age = 36 }`.
  - **Dictionary or map** — arbitrary keys associated with values, such as `users[id] = user`.
  - **Set** — keys represent members, often with `true` values: `{ apple = true, pear = true }`.
  - **Multimap or index** — a key maps to a collection of values, such as `by_tag[tag] = { item1, item2 }`.
  - **Nested data** — tables inside tables represent trees, configuration, JSON-like data, and other hierarchies.
  - **Graph** — keys or values reference other tables or nodes; cycles are possible.
  - **Object and namespace** — tables hold fields and methods; metatables can add lookup and operator behavior.
  - **Module** — a table groups exported functions and values.
  - **Lookup table** — maps inputs to precomputed values or functions.
  - **Memoization cache** — stores results by input key.
  - **State or environment** — stores mutable application state or variable bindings.
  - **Metatable** — a table that defines behavior for another value through metamethods.
  - **Weak table** — a table with weak keys or values, commonly used for caches and associations that shouldn’t keep objects alive.
  
  These uses overlap: a table can be a record and contain a sequence, or serve as a graph node and have methods. So helpers should either be general across arbitrary keys or clearly named for a specific shape, such as your `iinsert` array helper.

--]]

-- ARRAY / SEQUENCE UTILITIES

-- ARRAY / SEQUENCE UTILITIES

---Inserts a value at a one-based position, or appends it when no position is given.
---@generic T
---@param self T[] Array to modify.
---@param value T Value to insert.
---@param pos? integer Insertion position; defaults to the end.
---@return T[] The modified array.
function table:array_insert(value, pos)
    table.insert(self, pos or (#self + 1), value)
    return self
end

---Appends each value from another array.
---@generic T
---@param self T[] Array to modify.
---@param values T[] Values to append, in order.
---@return T[] The modified array.
function table:array_append_all(values)
    for _, value in ipairs(values) do
        self[#self + 1] = value
    end
    return self
end

---Removes and returns the value at a one-based position.
---@generic T
---@param self T[] Array to modify.
---@param pos? integer Position to remove; defaults to the last element.
---@return T? The removed value, or nil if the array is empty.
function table:array_remove_at(pos)
    return table.remove(self, pos)
end

---Finds the first array position whose value equals the given value.
---@generic T
---@param self T[] Array to search.
---@param value T Value to find.
---@return integer? One-based position, or nil if absent.
function table:array_index_of(value)
    for i, item in ipairs(self) do
        if item == value then return i end
    end
end

---Returns array values for which the predicate returns true.
---@generic T
---@param self T[] Array to search.
---@param predicate fun(value: T, index: integer): boolean Test for each value and its one-based position.
---@return T[] A new array containing the matching values.
function table:array_filter(predicate)
    local result = {}
    for i, value in ipairs(self) do
        if predicate(value, i) then
            result[#result + 1] = value
        end
    end
    return result
end

---Transforms each array value and returns the results in a new array.
---@generic T, U
---@param self T[] Array to transform.
---@param transform fun(value: T, index: integer): U Transform for each value and its one-based position.
---@return U[] A new array of transformed values.
function table:array_map(transform)
    local result = {}
    for i, value in ipairs(self) do
        result[i] = transform(value, i)
    end
    return result
end

-- GENERAL TABLE / MAP UTILITIES

---Checks whether a key has a non-nil raw value in the table.
---@generic K, V
---@param self table<K, V> Table to check.
---@param key K Key to look up.
---@return boolean True when the key maps to a non-nil value.
function table:has_key(key)
    return rawget(self, key) ~= nil
end

---Assigns a value to a key and returns the table.
---@generic K, V
---@param self table<K, V> Table to modify.
---@param key K Key to assign.
---@param value V Value to store.
---@return table<K, V> The modified table.
function table:set(key, value)
    self[key] = value
    return self
end

---Removes a key and returns its previous value.
---@generic K, V
---@param self table<K, V> Table to modify.
---@param key K Key to remove.
---@return V? The previous value, or nil if the key was absent.
function table:delete(key)
    local value = self[key]
    self[key] = nil
    return value
end

---Copies all key-value pairs from another table into this table.
---@generic K, V
---@param self table<K, V> Table to modify.
---@param source table<K, V> Table whose entries are copied; matching keys are overwritten.
---@return table<K, V> The modified table.
function table:merge(source)
    for key, value in pairs(source) do
        self[key] = value
    end
    return self
end

---Copies the table's entries without copying nested values.
---@generic K, V
---@param self table<K, V> Table to copy.
---@return table<K, V> A shallow copy with the same metatable.
function table:shallow_copy()
    local result = {}
    for key, value in pairs(self) do
        result[key] = value
    end
    return setmetatable(result, getmetatable(self))
end

---Collects the table's keys into an array.
---@generic K, V
---@param self table<K, V> Table to read.
---@return K[] An array of keys; order is unspecified.
function table:keys()
    local result = {}
    for key in pairs(self) do
        result[#result + 1] = key
    end
    return result
end

---Collects the table's values into an array.
---@generic K, V
---@param self table<K, V> Table to read.
---@return V[] An array of values; order is unspecified.
function table:values()
    local result = {}
    for _, value in pairs(self) do
        result[#result + 1] = value
    end
    return result
end

---Keeps entries for which the predicate returns true.
---@generic K, V
---@param self table<K, V> Table to read.
---@param predicate fun(key: K, value: V): boolean Test for each key-value pair.
---@return table<K, V> A new table containing the matching entries.
function table:filter_pairs(predicate)
    local result = {}
    for key, value in pairs(self) do
        if predicate(key, value) then
            result[key] = value
        end
    end
    return result
end

---Transforms each value while retaining its key.
---@generic K, V, U
---@param self table<K, V> Table to read.
---@param transform fun(key: K, value: V): U Transform for each key-value pair.
---@return table<K, U> A new table with transformed values.
function table:map_values(transform)
    local result = {}
    for key, value in pairs(self) do
        result[key] = transform(key, value)
    end
    return result
end

---Calls a function once for each key-value pair.
---@generic K, V
---@param self table<K, V> Table to iterate over.
---@param transform fun(key: K, value: V) Function called for each pair; iteration order is unspecified.
function table:for_each_pair(transform)
    for key, value in pairs(self) do
        transform(key, value)
    end
end

---Makes a recursive copy of the table, preserving cycles and shared references.
---@generic K, V
---@param self table<K, V> Table to copy.
---@return table<K, V> A deep copy, with its metatable copied when accessible.
function table:deep_copy()
    local seen = {}

    local function copy(value)
        if type(value) ~= "table" then return value end
        if seen[value] then return seen[value] end

        local result = {}
        seen[value] = result

        for key, item in pairs(value) do
            result[copy(key)] = copy(item)
        end

        local mt = getmetatable(value)
        if type(mt) == "table" then
            setmetatable(result, copy(mt))
        end

        return result
    end

    return copy(self)
end

---Prints the table's key-value pairs recursively.
---@param self table Table to print.
---@param done? table<string, boolean> Keys already visited, used to avoid revisiting nested tables.
---@param indent? integer Current indentation depth; defaults to zero.
---@return nil
function table:print(done, indent)
    local write  = function(a, ...) io.write(a:format(...)) end
    local writel = function(a, ...)    print(a:format(...)) end

    done    = done or {}
    indent  = indent or 0

    local tab = function(offset) return ("  "):rep(indent + (offset or 0)) end

    writel("%s{", tab())   
        for _k, _v in pairs(self) do
            local k = tostring(_k)
            local v = _v

            if type(v) == "table" and done[k] then
                done[k] = true
                write("%s[%s]  =  ", tab(1), k)
                v:print(done, indent + 1)
            else
                writel("%s[%s]  =  %s", tab(1), k, tostring(v))
            end
        end
    writel("}")
end

-- TABLE COMPARISON UTILITIES

---Compares keys and immediate values; nested tables are compared by identity.
---@generic K, V
---@param self table<K, V> First table.
---@param other table<K, V> Table to compare with.
---@return boolean True when both tables have the same keys and immediate values.
function table:shallow_equals(other)
    if self == other then return true end

    for key, value in pairs(self) do
        if rawget(other, key) ~= value then return false end
    end
    for key in pairs(other) do
        if rawget(self, key) == nil then return false end
    end
    return true
end

---Recursively compares table values and checks matching table references in cycles.
---@generic K, V
---@param self table<K, V> First table.
---@param other table<K, V> Table to compare with.
---@return boolean True when keys and recursively compared values match.
function table:deep_equals(other)
    local left_to_right, right_to_left = {}, {}

    local function equal(left, right)
        if left == right then return true end
        if type(left) ~= "table" or type(right) ~= "table" then return false end

        if left_to_right[left] or right_to_left[right] then
            return left_to_right[left] == right and right_to_left[right] == left
        end

        left_to_right[left] = right
        right_to_left[right] = left

        for key, left_value in pairs(left) do
            local right_value = rawget(right, key)
            if right_value == nil or not equal(left_value, right_value) then
                return false
            end
        end
        for key in pairs(right) do
            if rawget(left, key) == nil then return false end
        end
        return true
    end

    return equal(self, other)
end

---Checks whether two tables have the same keys, regardless of their values.
---@generic K, V
---@param self table<K, V> First table.
---@param other table<K, any> Table to compare with.
---@return boolean True when both tables contain the same keys.
function table:has_same_keys(other)
    for key in pairs(self) do
        if rawget(other, key) == nil then return false end
    end
    for key in pairs(other) do
        if rawget(self, key) == nil then return false end
    end
    return true
end

---Checks whether every key-value pair in this table matches a pair in another.
---@generic K, V
---@param self table<K, V> Table whose entries must be present in `other`.
---@param other table<K, V> Table to check against.
---@return boolean True when all entries in this table match entries in `other`.
function table:is_subset_of(other)
    for key, value in pairs(self) do
        if rawget(other, key) ~= value then return false end
    end
    return true
end

---Checks whether any value in the table equals the given value.
---@generic K, V
---@param self table<K, V> Table to search.
---@param value V Value to find.
---@return boolean True when an equal value is present.
function table:contains_value(value)
    for _, item in pairs(self) do
        if item == value then return true end
    end
    return false
end
