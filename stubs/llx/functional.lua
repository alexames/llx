---@meta

---@class llx.functional
local functional = {}

-- Iterators
---@param a integer
---@param b? integer
---@param c? integer
---@return fun(): integer?, integer
function functional.range(a, b, c) end

---@param a integer
---@param b? integer
---@param c? integer
---@return fun(): integer?, integer
function functional.range_inclusive(a, b, c) end

---@param start? number
---@param step? number
---@return fun(): number
function functional.count(start, step) end

---@param sequence any
---@return fun(): integer?, any
function functional.cycle(sequence) end

---@param element any
---@param times? integer
---@return fun(): integer?, any
function functional.repeat_elem(element, times) end

-- Operations (function-first)
---@param lambda fun(...): any
---@param ... any
---@return llx.List
function functional.map(lambda, ...) end

---@param lambda fun(value: any): boolean
---@param sequence any
---@return fun(): integer?, any
function functional.filter(lambda, sequence) end

---@param predicate fun(value: any): boolean
---@param sequence any
---@return fun(): integer?, any
function functional.take_while(predicate, sequence) end

---@param predicate fun(value: any): boolean
---@param sequence any
---@return fun(): integer?, any
function functional.drop_while(predicate, sequence) end

---@param predicate fun(value: any): boolean
---@param sequence any
---@return any?
function functional.find(predicate, sequence) end

---@param predicate fun(value: any): boolean
---@param sequence any
---@return integer?
function functional.find_index(predicate, sequence) end

---@param predicate fun(value: any): boolean
---@param sequence any
---@return llx.List, llx.List
function functional.partition(predicate, sequence) end

-- Reductions (sequence-first)
---@param sequence any
---@param lambda fun(acc: any, value: any): any
---@param initial_value? any
---@return any
function functional.reduce(sequence, lambda, initial_value) end

---@param sequence any
---@param lambda fun(acc: any, value: any): any
---@param initial_value? any
---@return llx.List
function functional.accumulate(sequence, lambda, initial_value) end

---@param sequence any
---@return any
function functional.min(sequence) end

---@param sequence any
---@return any
function functional.max(sequence) end

---@param sequence any
---@return number
function functional.sum(sequence) end

---@param sequence any
---@return number
function functional.product(sequence) end

---@param predicate fun(value: any): boolean
---@param sequence any
---@return boolean
function functional.any(predicate, sequence) end

---@param predicate fun(value: any): boolean
---@param sequence any
---@return boolean
function functional.all(predicate, sequence) end

---@param predicate fun(value: any): boolean
---@param sequence any
---@return boolean
function functional.none(predicate, sequence) end

-- Combinators
---@param func function
---@param ... any
---@return function
function functional.partial(func, ...) end

---@param ... function
---@return function
function functional.compose(...) end

---@param ... function
---@return function
function functional.pipe(...) end

---@param func function
---@param n integer
---@return function
function functional.curry(func, n) end

---@param func function
---@return function
function functional.flip(func) end

---@param predicate function
---@return function
function functional.negate(predicate) end

---@param func function
---@return function
function functional.once(func) end

---@param value any
---@return fun(): any
function functional.constant(value) end

---@param func function
---@param key_func? function
---@return function
function functional.memoize(func, key_func) end

---@param sep any
---@param sequence any
---@return fun(): integer?, any
function functional.interpose(sep, sequence) end

---@param sequence any
---@param key_fn fun(value: any): any
---@return table<any, any>
function functional.index_by(sequence, key_fn) end

---@param sequence any
---@param key_fn fun(value: any): any
---@return llx.List
function functional.chunk_by(sequence, key_fn) end

---@param sequence any
---@param n integer
---@return llx.List
function functional.take_last(sequence, n) end

---@param sequence any
---@param n integer
---@return llx.List
function functional.drop_last(sequence, n) end

---@param sequence any
---@return fun(state: any, control: any): any, number
function functional.running_min(sequence) end

---@param sequence any
---@return fun(state: any, control: any): any, number
function functional.running_max(sequence) end

---@param sequence any
---@return fun(state: any, control: any): any, number
function functional.running_sum(sequence) end

---@param sequence any
---@return fun(state: any, control: any): any, number
function functional.running_average(sequence) end

-- Iterators, transformations and combinators, alphabetically
---@param iterable any
---@param n integer
---@return fun(): integer?, llx.List
function functional.batched(iterable, n) end

---@param ... any
---@return fun(): integer?, any ...
function functional.cartesian_product(...) end

---@param ... any
---@return fun(): integer?, any
function functional.chain(...) end

---@param sequence any
---@param r integer
---@return fun(): integer?, any
function functional.combinations(sequence, r) end

---@param sequence any
---@param r integer
---@return fun(): integer?, any ...
function functional.combinations_with_replacement(sequence, r) end

---@param sequence any
---@return fun(): integer?, any
function functional.compact(sequence) end

---@param sequence any
---@param selectors any
---@return fun(): integer?, any
function functional.compress(sequence, selectors) end

---@param sequence any
---@param key_func? fun(value: any): any
---@return llx.List
function functional.distinct(sequence, key_func) end

---@param sequence any
---@param key_func? fun(value: any): any
---@return llx.List
function functional.unique(sequence, key_func) end

---@param sequence any
---@param start? integer
---@return fun(state: any, control: any): any, integer, any
function functional.enumerate(sequence, start) end

---@param predicate? fun(value: any): boolean
---@param sequence any
---@return fun(): integer?, any
function functional.filterfalse(predicate, sequence) end

---@param lambda fun(value: any): any
---@param sequence any
---@return fun(): integer?, any
function functional.flatmap(lambda, sequence) end

---@param sequence any
---@return fun(): integer?, any
function functional.flatten(sequence) end

---@param sequence any
---@param depth? integer
---@return llx.List
function functional.flatten_deep(sequence, depth) end

---@param iterator function
---@param state? any
---@param control? any
---@param closing? any
---@return function, nil, nil, any
function functional.generator(iterator, state, control, closing) end

---@param sequence any
---@param key_func? fun(value: any): any
---@return fun(): any, llx.List?
function functional.group_by(sequence, key_func) end

---@param ... any
---@return any ...
function functional.identity(...) end

---@param ... any
---@return fun(): integer?, any
function functional.interleave(...) end

---@param f fun(value: any): any
---@param seed any
---@return fun(): integer?, any
function functional.iterate(f, seed) end

---@param ... function
---@return fun(...: any): llx.List
function functional.juxt(...) end

---@param sequence any
---@param key_func fun(value: any): any
---@return any
function functional.max_by(sequence, key_func) end

---@param sequence any
---@param key_func fun(value: any): any
---@return any
function functional.min_by(sequence, key_func) end

---@param sequence any
---@return fun(state: any, control: any): any, any, any
function functional.pairwise(sequence) end

---@param func function
---@param ... any
---@return function
function functional.partial_right(func, ...) end

---@param sequence any
---@return table # callable iterator with a `peek` method
function functional.peekable(sequence) end

---@param sequence any
---@param r? integer
---@return fun(): integer?, any
function functional.permutations(sequence, r) end

---@param sequence any
---@param f fun(acc: any, value: any): any
---@param init? any
---@return any
function functional.reduce_right(sequence, f, init) end

---@param sequence any
---@param n integer
---@return llx.List
function functional.sample(sequence, n) end

---@param sequence any
---@param f fun(acc: any, value: any): any
---@param init? any
---@return fun(): integer?, any
function functional.scan(sequence, f, init) end

---@param sequence any
---@return llx.List
function functional.shuffle(sequence) end

---@param sequence any
---@param start? integer
---@param stop? integer
---@param step? integer
---@return fun(): integer?, any
function functional.slice(sequence, start, stop, step) end

---@param sequence any
---@param n integer
---@return fun(): integer?, any ...
function functional.sliding_window(sequence, n) end

---@param sequence any
---@param key_func fun(value: any): any
---@return llx.List
function functional.sort_by(sequence, key_func) end

---@param sequence any
---@param cmp? fun(a: any, b: any): boolean
---@return llx.List
function functional.sorted(sequence, cmp) end

---@param sequence any
---@param pred function
---@return llx.List
function functional.split_when(sequence, pred) end

---@param lambda function
---@param ... any
---@return fun(): any
function functional.star_map(lambda, ...) end

---@param sequence any
---@param n integer
---@return fun(): integer?, any
function functional.take_nth(sequence, n) end

---@param func fun(value: any)
---@param sequence any
---@return fun(): integer?, any
function functional.tap(func, sequence) end

---@param sequence any
---@param n? integer
---@return function ...
function functional.tee(sequence, n) end

---@param f function
---@param seed any
---@return fun(): integer?, any
function functional.unfold(f, seed) end

---@param sequence any
---@param key_func? fun(value: any): any
---@return llx.List
function functional.unique_justseen(sequence, key_func) end

---@param sequence any
---@return llx.List ...
function functional.unzip(sequence) end

---@param func function
---@param wrapper function
---@return function
function functional.wrap(func, wrapper) end

---@param ... any
---@return fun(state: any, control: any): any, any ...
function functional.zip(...) end

---@param iterators function[]
---@param result_handler function
---@return function
function functional.zip_impl(iterators, result_handler) end

---@param ... any
---@return fun(state: any, control: any): any, any ...
function functional.zip_longest(...) end

---@param ... any
---@return fun(state: any, control: any): any, table?
function functional.zip_packed(...) end

---@param f function
---@param ... any
---@return llx.List
function functional.zip_with(f, ...) end

return functional
