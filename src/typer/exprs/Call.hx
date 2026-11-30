package typer.exprs;
/**
 * call expr translated
 * @param expr 
 * @param info 
 * @return MacroExpr
 * @see https://go.dev/ref/spec#Calls
 */
function typeCallExpr(expr:GoAst.CallExpr, info:Info):MacroExpr {
	// These Go specializations differ only in return type, which Haxe cannot
	// use to choose an overload. Lower the standard-library conversion directly.
	if (info.global.path == "internal.strconv" && expr.fun.id == "IndexExpr"
		&& expr.fun.x.id == "Ident" && expr.fun.x.name == "bool2" && expr.args.length == 1) {
		final condition = typer.exprs.Expr.typeExpr(expr.args[0], info);
		final value = macro ((if ($condition) 1 else 0) : go.GoInt);
		return typer.exprs.Expr.explicitConversion(basic(int_kind), typeof(expr, info, false), value, info);
	}
	var args:Array<Expr> = [];
	var tupleArg:Expr = null;
	var forceType = false;
	function returnExpr(e:Expr):MacroExpr {
		switch e.expr {
			case ECall(expr, params):
				switch expr.expr {
					case EMeta(s, e):
						if (s.name == ":define") {
							switch e.expr {
								case ECall(_, params): // Go.typeFunction(...)
									switch params[0].expr {
										case ECall(e3, _): // Go.typeFunction(...())
											expr = e3;
										default: // Go.typeFunction(...)
											expr = params[0];
									}
								default:
							}
						}
					default:
				}
				e.expr = ECall(expr, params);
			default:
		}
		if (tupleArg != null) {
			var fvar = macro {};
			switch e.expr {
				case ECall(f, args):
					fvar = macro var __f__ = $f;
					e = macro __f__($a{args});
				default:
			}
			switch tupleArg.expr {
				case EBlock(exprs):
					exprs.unshift(fvar);
					exprs.unshift(macro @:tupleArg var __tmp__ = $tupleArg);
				default:
					e = macro({
						@:tupleArg var __tmp__ = $tupleArg;
						$fvar;
						var __tmp__ = $tupleArg;
						$e;
					});
			}
		}
		if (expr.originalCallbacks != null) {
			final resultType = typeof(expr, info, false);
			final results = switch resultType {
				case tuple(_, _): getReturnTupleType(resultType);
				default: [resultType];
			};
			var converted = false;
			final fields:Array<ObjectField> = [
				for (i in 0...results.length) {
					final field = "_" + i;
					final value = results.length == 1 ? macro __callResult : macro __callResult.$field;
					final original = typeof(expr.originalCallbacks[i], info, false);
					final adapted = adaptGenericCallback(value, results[i], original, false, info);
					if (adapted != null)
						converted = true;
					{field: field, expr: adapted ?? value};
				}
			];
			if (converted) {
				final value = fields.length == 1 ? fields[0].expr : toExpr(EObjectDecl(fields));
				e = macro { final __callResult = $e; $value; };
			}
		}
		if (forceType) {
			final t = typeof(expr, info, false);
			if (t == invalidType)
				return e;
			final ct = toComplexType(t, info);
			e = macro($e : $ct);
		}
		return e;
	}
	function genArgs(translateType:Bool, pos:Int = 0, ?elem:GoType) {
		final exprArgs = expr.args.slice(pos);
		args = [for (arg in exprArgs) typer.exprs.Expr.typeExpr(arg, info)];
		if (args.length == 1) {
			final t = typeof(exprArgs[0], info, false);
			if (t != null) {
				switch t {
					case tuple(len, _):
						if (len > 1) {
							tupleArg = args[0];
							final tuples = getReturnTupleType(t);
							for (i in 0...tuples.length) {
								final fieldName = "_" + i;
								final type = toComplexType(tuples[i], info);
								args[i] = macro(__tmp__.$fieldName : $type);
							}
						}
					default:
				}
			}
		}
		var type = typeof(expr.fun, info, false);
		// ellipsis
		if (expr.ellipsis != 0) {
			var last = args.pop();
			var t = typeof(exprArgs[exprArgs.length - 1], info, false);
			if (elem != null)
				t = GoType.sliceType({get: () -> elem});
			last = Ellipsis.typeRest(last, t, info);
			args.push(last);
		}
		if (translateType && type != null) {
			if (isInvalid(type)) { // set standard library expected call arguments
				if (expr.fun.id == "SelectorExpr") {
					var fun:GoAst.SelectorExpr = expr.fun;
					if (fun.x.id == "Ident") {
						switch fun.x.name {
							case "unsafe":
								args[0] = typer.exprs.Expr.toAnyInterface(args[0], invalidType, info);
						}
					}
				}
				return;
			}
			// trace("ABC");
			// final t = typeof(expr.calle,info,false);
			var skip = 0;
			if (expr.typeArgs != null) {
				forceType = true;
				// TODO: generic funcs
				/*skip = expr.typeArgs.length;
					expr.typeArgs.reverse();
					for (typeArg in expr.typeArgs) {
						final typeOfTypeArg = typeof(typeArg, info, false);
						final value = typer.exprs.Expr.defaultValue(typeOfTypeArg, info);
						args.unshift(value);
					}
					forceType = true; */
			}
			var sig = getSignature(type);
			if (sig != null) {
				switch sig {
					case signature(variadic, _.get() => params, _, _, _):
						// params:Array<GoType>
						// args:Array<Expr>
						// exprArgs:Array<GoAst.Expr>
						// args:Array<Expr>
						for (i in skip...args.length + (expr.ellipsis > 0 ? -1 : 0)) {
							var fromType = getVar(typeof(exprArgs[i - skip], info, false));
							var toType = switch args[i].expr {
								case EConst(CIdent("null")):
									getVar(params[i - skip]);
								default:
									getOriginVar(fromType, params[i - skip], expr.instanced ?? []);
							}
							final oldToType = getVar(params[i - skip]);
							if (!isAnyInterface(oldToType) && isAnyInterface(toType))
								toType = oldToType;
							//if (expr.typeArgs != null && expr.typeArgs.length > 0)
							//	trace(typeof(expr.typeArgs[0], info, false));
							if (variadic && params.length <= i + 1 - skip) {
								toType = getElem(params[params.length - 1]);
							}
							//trace(isRef(fromType), isRef(toType), expr.typeArgs != null);
							if (isRef(fromType) && isRef(toType) && expr.typeArgs != null && expr.typeArgs.length > i - skip) {
								//trace("here");
								final t = typeof(expr.typeArgs[0], info, false);
								if (goTypesEqual(getElem(fromType), t, 5)) {
									final elem = getElem(toType);
									toType = pointerType({get: () -> elem});
								}
							}
							// trace(new gen.Printer().printExpr(args[i]));
							// trace(fromType, toType, tupleArg != null);
							if (tupleArg != null) {
								switch getVar(typeof(exprArgs[0 - skip], info, false)) {
									case tuple(_, _.get() => types):
										fromType = getVar(types[i - skip]);
									default:
								}
							}
							args[i] = typer.exprs.Expr.explicitConversion(fromType, toType, args[i], info);
							final arg = exprArgs[i - skip];
							final typeArgs = switch arg?.id {
								case "Ident": arg.typeArgs;
								case "SelectorExpr": arg.sel.typeArgs;
								default: null;
							};
							if (typeArgs != null && typeArgs.length > 0) {
								switch getSignature(fromType) {
									case signature(_, _.get() => params, _.get() => results, _, _):
										args[i] = Index.typeFunctionLiteral([], params, results, args[i], info, true);
									default:
								}
							}
							args[i] = adaptGenericCallback(args[i], fromType, toType, true, info) ?? args[i];
						}
					default:
				}
			}
		}
	}
	final isFunction = GoAst.isFunction(expr.fun, info);
	if (!isFunction) {
		final ct = typeExprType(expr.fun, info);
		var e = typer.exprs.Expr.typeExpr(expr.args[0], info);
		final fromType = typeof(expr.args[0], info, false);
		final toType = typeof(expr.fun, info, false);
		if (typer.exprtypes.ExprType.isAnyInterface(toType) && !HaxeAst.isRestExpr(e)) {
			return typer.exprs.Expr.toAnyInterface(e, fromType, info);
		}
		return returnExpr(typer.exprs.Expr.implicitConversion(e, ct, fromType, toType, info));
	}
	final callee = switch expr.fun.id {
		case "IndexExpr", "IndexListExpr": expr.fun.x;
		default: expr.fun;
	};
	// unsafe.String(&b[i], n) and unsafe.Slice(&b[i], n): a pointer to an
	// element does not know its slice here, so the slice is taken from b
	if (callee.id == "SelectorExpr" && callee.sel.objPath == "unsafe" && (callee.sel.name == "String" || callee.sel.name == "Slice")
		&& expr.args.length == 2 && expr.args[0].id == "UnaryExpr" && expr.args[0].op == GoAst.Token.AND && expr.args[0].x.id == "IndexExpr") {
		final element:GoAst.IndexExpr = expr.args[0].x;
		final source = typer.exprs.Expr.typeExpr(element.x, info);
		final int = basic(int_kind);
		final start = typer.exprs.Expr.explicitConversion(typeof(element.index, info, false), int,
			typer.exprs.Expr.typeExpr(element.index, info), info);
		final length = typer.exprs.Expr.explicitConversion(typeof(expr.args[1], info, false), int,
			typer.exprs.Expr.typeExpr(expr.args[1], info), info);
		final slice = macro $source.__slice__(($start : go.GoInt), ($start : go.GoInt) + ($length : go.GoInt));
		if (callee.sel.name == "Slice")
			return slice;
		return macro($slice : go.GoString);
	}
	// TypeFor's type argument is gone at run time (Haxe erases it), so the
	// call becomes the reflected type, as TypeOf has it for a value.
	if (callee.id == "SelectorExpr" && callee.sel.objPath == "reflect" && callee.sel.name == "TypeFor" && expr.typeArgs?.length == 1) {
		final t = typer.exprtypes.ExprType.toReflectType(typeof(expr.typeArgs[0], info, false), info, [], false);
		return macro (new go._internal.internal.reflect.Reflect._Type_asInterface(go.Go.pointer(new go._internal.internal.reflect.Reflect._Type($t)),
			null) : go._internal.reflect.Reflect_type_.Type_);
	}
	if (callee.id == "SelectorExpr" && callee.sel.objPath == "errors" && callee.sel.name == "AsType" && expr.typeArgs?.length == 1) {
		final target = typeof(expr.typeArgs[0], info, false);
		final ct = toComplexType(target, info);
		final zero = typer.exprs.Expr.defaultValue(target, info);
		final pointer = typer.exprs.Expr.toAnyInterface(macro go.Go.pointer(__errorResult, true), pointerType({get: () -> target}), info);
		genArgs(true);
		return macro ({
			final __error:go.Error = ${args[0]};
			var __errorResult:$ct = $zero;
			final __errorMatched = go._internal.errors.Errors_as.as(__error, $pointer);
			{_0: __errorResult, _1: __errorMatched};
		});
	}
	switch expr.fun.id {
		case "IndexExpr", "IndexListExpr":
			var t = typeof(expr.fun.x, info, false);
			t = getUnderlyingRefNamed(t);
			switch t {
				case signature(_, _, _, _, _): // generic param
					final fun = specialize(typer.exprs.Expr.typeExpr(expr.fun.x, info), expr, info);
					genArgs(true);
					final call = macro $fun($a{args});
					return expr.originalCallbacks != null || isRef(typeof(expr, info, false)) ? returnExpr(call) : call;
				default:
			}
		case "ArrayType":
			return Assert.typeAssertExpr({
				type: expr.fun,
				x: expr.args[0],
				lparen: 0,
				rparen: 0,
			}, info);
		case "SelectorExpr":
			expr.fun.x = GoAst.escapeParensRaw(expr.fun.x);
			final selKind = typer.exprs.Selector.selectorKind(expr.fun);
			final selType = typeof(expr.fun, info, false);
			switch selType {
				case signature(_, _, _, _):
					final recv = typeof(expr.fun.recv, info, false);
					switch recv {
						case _var(_, _.get() => type):
							final xType = typeof(expr.fun.x, info, false);
							final xTypePointer = isPointer(xType);
						default:
					}
				default:
			}
			switch expr.fun.sel.name {
				case "String":
					// expr.fun.sel.name = "ToString"; // titled in order to export
					if (typeof(expr.type, info, false).match(basic(string_kind))) {
						var e = typer.exprs.Expr.typeExpr(expr.fun, info);
						genArgs(true);
						return returnExpr(macro($e($a{args}) : go.GoString));
					}
				case "Exit":
					if (expr.fun.x.id == "Ident" && expr.fun.x.name == "os") {
						genArgs(true);
						return (macro @:define("(sys || hxnodejs)") Sys.exit($a{args}));
					}
				case "Sizeof", "Offsetof", "Alignof":
					if (expr.fun.x.id == "Ident" && expr.fun.x.name == "unsafe") {
						final args = [for (i in 0...expr.args.length) {
							final e = typer.exprs.Expr.typeExpr(expr.args[i], info);
							final t = typer.exprtypes.ExprType.typeof(expr.args[i], info, false);
							// function toAnyInterface(x:Expr, t:GoType, info:Info, needWrapping:Bool = true):MacroExpr {
							typer.exprs.Expr.toAnyInterface(e, t, info);
						}];
						var e = typer.exprs.Expr.typeExpr(expr.fun, info);
						return returnExpr(macro $e($a{args}));
					}
			}
		case "FuncLit":
			final expr = FunctionLiteral.typeFuncLit(expr.fun, info);
			genArgs(true);
			return returnExpr(macro({
				var a = $expr;
				a($a{args});
			}));
		case "Ident":
			if (!info.renameIdents.exists(expr.fun.name) && info.localIdents.indexOf(untitle(expr.fun.name)) == -1) {
				final funcName = expr.fun.name;
				switch funcName {
					case "panic":
						genArgs(false);
						return returnExpr(macro throw ${typer.exprs.Expr.toAnyInterface(args[0], typeof(expr.args[0], info, false), info)});
					case "recover":
						return returnExpr(macro({
							final r = go.Go.recover_exception;
							go.Go.recover_exception = null;
							r;
						}));
					case "min", "max":
						genArgs(false);
						return (macro go.Go.$funcName($a{args}));
					case "append":
						final t = typeof(expr.args[0], info, false);
						var eType = t;
						eType = getElem(eType);
						genArgs(false, eType);
						var e = args.shift();
						if (args.length == 0)
							return returnExpr(e);

						for (i in 0...args.length) {
							final aType = typeof(expr.args[i + 1], info, false);
							args[i] = typer.exprs.Expr.explicitConversion(aType, eType, args[i], info);
						}
						var ct = toComplexType(typeof(expr, info, false), info);
						var e = macro $e.__append__($a{args});
						if (!HaxeAst.isInvalidComplexType(ct))
							e = macro($e : $ct);
						return returnExpr(e);
					case "copy":
						genArgs(false);
						// return returnExpr(macro go.Go.copySlice($a{args}));
						return returnExpr(macro ${args[0]}.__copyTo__($a{args.slice(1)}));
					case "delete":
						var e = typer.exprs.Expr.typeExpr(expr.args[0], info);
						var key = typer.exprs.Expr.typeExpr(expr.args[1], info);
						var t = typeof(expr.args[0], info, false);
						t = getUnderlying(t);
						switch removeTypeParam(t) {
							case mapType(_.get() => var keyType, _):
								key = typer.exprs.Expr.explicitConversion(typeof(expr.args[1], info, false), keyType, key, info, false);
							case invalidType:
							case tuple(_, _.get() => vars):
								return (macro {
									final e = $e;
									e._0.__remove__(e._1);
								});
							default:
								throw info.panic() + "first arg of delete builtin function not of type map: " + t;
						}
						return returnExpr(macro if ($e != null) $e.__remove__($key));
					case "clear":
						genArgs(false);
						final t = getUnderlying(typeof(expr.args[0], info, false));
						final s = args[0];
						switch t {
							case sliceType(_.get() => elem):
								final value = typer.exprs.Expr.defaultValue(elem, info, false) ?? macro null;
								return (macro {
									final s = $s;
									for (i in 0...s.length) {
										s[i] = $value;
									}
								});
							default:
								return returnExpr(macro $s.__clear__());
						}
					case "print":
						genArgs(true, 0);
						if (args.length == 0)
							return returnExpr(macro go.Go.print(""));
						for (i in 0...args.length) {
							args[i] = exprToString(typeof(expr.args[i], info, false), basic(string_kind), args[i], info);
						}
						return returnExpr(macro go.Go.print($a{args}));
					case "println":
						genArgs(true, 0);
						if (args.length == 0)
							return returnExpr(macro go.Go.println(""));
						for (i in 0...args.length) {
							args[i] = exprToString(typeof(expr.args[i], info, false), basic(string_kind), args[i], info);
						}
						return returnExpr(macro go.Go.println($a{args}));
					case "complex":
						genArgs(false);
						return returnExpr(macro new go.GoComplex128($a{args}));
					case "real":
						var e = typer.exprs.Expr.typeExpr(expr.args[0], info);
						var t = typeof(expr.args[0], info, false);
						final toType = GoType.basic(complex128_kind);
						final ct = toComplexType(toType, info);
						e = typer.exprs.Expr.implicitConversion(e, ct, t, toType, info);
						return returnExpr(macro $e.real);
					case "imag":
						var e = typer.exprs.Expr.typeExpr(expr.args[0], info);
						var t = typeof(expr.args[0], info, false);
						final toType = GoType.basic(complex128_kind);
						final ct = toComplexType(toType, info);
						e = typer.exprs.Expr.implicitConversion(e, ct, t, toType, info);
						return returnExpr(macro $e.imag);
					case "close":
						var e = typer.exprs.Expr.typeExpr(expr.args[0], info);
						var t = typeof(expr.args[0], info, false);
						return returnExpr(macro if ($e != null) $e.__close__());
					case "cap":
						var e = typer.exprs.Expr.typeExpr(expr.args[0], info);
						var t = typeof(expr.args[0], info, false);
						return returnExpr(macro $e.capacity);
					case "len":
						var e = typer.exprs.Expr.typeExpr(expr.args[0], info);
						var t = typeof(expr.args[0], info, false);
						t = getUnderlying(t);
						return returnExpr(macro($e.length));
					case "new": // create default value put into pointer
						var t = typeExprType(expr.args[0], info);
						switch t {
							case TPath(_), TFunction(_, _), TAnonymous(_):
								var t = typeof(expr.args[0], info, false);
								var value = typer.exprs.Expr.newValue(t, info);
								if (!isRefValue(t)) {
									value = macro go.Go.pointer($value);
								} else {
									value = typer.exprs.Expr.setRef(value, t, info);
								}
								return returnExpr(value);
							default:
						}
					case "make":
						var type = typeof(expr.args[0], info, false);
						genArgs(false, 1);
						var size = args[0];
						var cap = args[1];

						var setCap:Bool = cap != null;
						if (size != null) {
							size = typer.exprs.Expr.explicitConversion(typeof(expr.args[1], info, false), basic(int_kind), size, info);
							size = macro($size : go.GoInt).toBasic();
						}
						if (cap != null) {
							cap = typer.exprs.Expr.explicitConversion(typeof(expr.args[2], info, false), basic(int_kind), cap, info);
						} else {
							cap = macro 0;
						}
						var p:TypePath = switch type {
							case named(path, _, _):
								namedTypePath(path, info);
							case typeParam(_, params):
								type = params[0];
								null;
							default:
								null;
						}
						final underlyingType = getUnderlying(type);
						var e = switch underlyingType {
							case sliceType(_.get() => elem):
								final param = toComplexType(elem, info);
								final p:TypePath = {name: "Slice", params: [TPType(param)], pack: ["go"]};
								CompositeLiteral.createSlice(p, elem, size, cap, returnExpr, info, null);
							case mapType(_.get() => key, _.get() => value):
								var keyType = toComplexType(key, info);
								var valueType = toComplexType(value, info);
								CompositeLiteral.createMap(underlyingType, keyType, valueType, [], info, toComplexType(type, info));
							case chanType(dir, _.get() => elem):
								var value = typer.exprs.Expr.defaultValue(elem, info);
								var param = toComplexType(elem, info);
								if (size == null)
									size = macro 0;
								if (p == null)
									p = {name: "Chan", pack: ["go"], params: [TPType(param)]};
								macro new $p($size, () -> $value);
							case invalidType:
								macro @:invalid_make null;
							default:
								trace(expr.fun.name, !info.renameIdents.exists(expr.fun.name));
								// trace(info.renameIdents);
								// throw info.panic() + "unknown make type: " + type;
								macro @:invalid_make null;
						}
						final ct = toComplexType(type, info);
						return returnExpr(macro($e : $ct));
				}
			}
	}
	var e = specialize(typer.exprs.Expr.typeExpr(expr.fun, info), expr, info);
	final type = typeof(expr.fun, info, false);
	if (args.length == 0) {
		genArgs(true, 0);
	}
	e = macro $e($a{args});
	return returnExpr(e);
}

private function specialize(fun:Expr, expr:GoAst.CallExpr, info:Info):Expr {
	if (expr.specialize == null || expr.typeArgs == null)
		return fun;
	final types = expr.specialize.map(i -> typeof(expr.typeArgs[i], info, false));
	// Inside generic code that isn't specialized itself, overloads pick the target
	if (Lambda.exists(types, t -> switch t {
		case typeParam(name, _): !info.typeParamMap.exists(name);
		default: false;
	}))
		return fun;
	final suffix = typer.decls.Function.specializationSuffix(types, info);
	function rename(e:Expr):Expr {
		return switch e.expr {
			case EConst(CIdent(name)): {expr: EConst(CIdent(name + suffix)), pos: e.pos};
			case EField(x, name, kind): {expr: EField(x, name + suffix, kind), pos: e.pos};
			case EParenthesis(inner): {expr: EParenthesis(rename(inner)), pos: e.pos};
			case EMeta(meta, inner): {expr: EMeta(meta, rename(inner)), pos: e.pos};
			default: e;
		}
	}
	return rename(fun);
}

private function adaptGenericCallback(value:Expr, concrete:GoType, origin:GoType, toGeneric:Bool, info:Info):Expr {
	final originalSignature = getSignature(origin);
	final concreteSignature = getSignature(concrete);
	if (originalSignature == null || concreteSignature == null)
		return null;

	function project(actual:GoType, formal:GoType):GoType {
		actual = getVar(actual);
		return isRef(actual) && isPointer(getVar(formal)) ? pointerType({get: () -> getElem(actual)}) : actual;
	}

	function convert(value:Expr, from:GoType, to:GoType):Expr {
		if (isPointer(from) && isRef(to))
			return macro $value == null ? null : $value.value;
		if (isRef(from) && isPointer(to))
			return typer.exprs.Expr.referencePointer(value, getElem(from), info) ?? value;
		return value;
	}

	return switch [concreteSignature, originalSignature] {
		case [signature(false, _.get() => params, _.get() => results, _, _),
			signature(false, _.get() => originals, _.get() => originalResults, _, _)]
			if (params.length == originals.length && results.length == originalResults.length && results.length <= 1):
			final generic = [for (i in 0...params.length) project(params[i], originals[i])];
			final specific = params.map(getVar);
			final ret = getVar(results[0]);
			final genericRet = results.length == 1 ? project(ret, originalResults[0]) : null;
			if (!Lambda.exists([for (i in 0...params.length) i], i -> generic[i] != specific[i]) && genericRet == ret)
				return null;
			final accepted = toGeneric ? generic : specific;
			final forwarded = toGeneric ? specific : generic;
			final args:Array<FunctionArg> = [
				for (i in 0...accepted.length) {name: "__callbackArg" + i, type: toComplexType(accepted[i], info)}
			];
			final expressions = [
				for (i in 0...args.length) convert(macro $i{args[i].name}, accepted[i], forwarded[i])
			];
			final call = macro __callback($a{expressions});
			final body = if (ret == null) {
				call;
			} else {
				final result = convert(macro __callbackResult, toGeneric ? ret : genericRet, toGeneric ? genericRet : ret);
				macro { final __callbackResult = $call; return $result; };
			};
			final callback = toExpr(EFunction(FAnonymous, {args: args, expr: body}));
			macro { final __callback = $value; __callback == null ? null : $callback; };
		default:
			null;
	}
}

private function exprToString(fromType:GoType, toType:GoType, expr:Expr, info:Info):MacroExpr {
	switch toType {
		case basic(string_kind):
			switch fromType {
				case basic(float32_kind), basic(float64_kind), basic(untyped_float_kind):
					return macro Std.string($expr);
				case basic(uint32_kind), basic(uint_kind), basic(untyped_int_kind):
					return macro Std.string((($expr : UInt) : Float));
				case basic(uint64_kind):
					return macro @:privateAccess (($expr).toBasic() : haxe.UInt64).toString();
				case basic(int64_kind):
					return macro @:privateAccess (($expr).toBasic() : haxe.Int64).toString();
				case basic(int_kind), basic(int8_kind), basic(uint8_kind), basic(int16_kind), basic(uint16_kind), basic(int32_kind):
					return expr;
				case basic(bool_kind):
					return expr;
				case basic(complex64_kind), basic(complex128_kind):
					return expr;
				case basic(string_kind):
					return expr;
				default:
			}
		default:
	}
	return expr;
}

private function getOriginVar(fromType:GoType, t:GoType, ?instanced:Array<String>):GoType {
	if (t == null)
		return t;
	switch t {
		case _var(_, _.get() => instantiated, _.get() => typeParam(name, _)) if (instanced != null && instanced.contains(name)):
			return instantiated;
		case _var(_, _.get() => instantiated, _.get() => typeParam(_, params)):
			if (params.length == 1) {
				return switch params[0] {
					case named("comparable", _, _, _, _): instantiated;
					default: params[0];
				};
			}
			var anyInterfaceIndex = -1;
			for (i in 0...params.length) {
				if (anyInterfaceIndex == -1 && isAnyInterface(params[i]))
					anyInterfaceIndex = i;
				if (goTypesEqual(fromType, params[i], 4))
					return params[i];
			}
			if (anyInterfaceIndex != -1)
				return params[anyInterfaceIndex];
		case _var(_, _.get() => instantiated, _.get() => param):
			final base = switch param {
				case pointerType(_.get() => elem), refType(_.get() => elem): elem;
				default: param;
			};
			switch base {
				case named(_, _, _, _, _.get() => typeArgs) if (typeArgs != null && Lambda.exists(typeArgs, isTypeParam)):
					return instantiated;
				default:
					return param;
			}
		default:
	}
	return getVar(t);
}
