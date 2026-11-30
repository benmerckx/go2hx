package typer.stmts;
/**
 * range statement translate
 * @param stmt 
 * @param info 
 * @return MacroExpr
 * @see https://go.dev/ref/spec#For_range
 */
function typeRangeStmt(stmt:GoAst.RangeStmt, info:Info):MacroExpr { // for stmt
	var x = typer.exprs.Expr.typeExpr(stmt.x, info);
	var xType = typeof(stmt.x, info, false);
	var isChan = false;
	var isArray = false;
	var intKind:Null<GoAst.BasicKind> = null;
	var yieldArity = -1;
	switch getUnderlying(xType) {
		case chanType(_, _):
			isChan = true;
		case arrayType(_, _):
			isArray = true;
		case basic(kind) if ((kind : Int) >= (GoAst.BasicKind.int_kind : Int) && (kind : Int) <= (GoAst.BasicKind.uintptr_kind : Int)):
			intKind = kind;
		case signature(_, _.get() => params, _) if (params.length == 1):
			switch getSignature(getVar(params[0])) {
				case signature(_, _.get() => yieldParams, _):
					yieldArity = yieldParams.length;
				default:
			}
		default:
	}
	x = HaxeAst.destructureExpr(x, xType).x;
	final assign = stmt.tok == ASSIGN;
	var key = null;
	var value = null;
	if (!assign) {
		if (stmt.key != null && stmt.key.id == "Ident") {
			key = macro $i{typer.exprs.Ident.nameIdent(stmt.key.name, false, true, info)};
		}
		if (stmt.value != null && stmt.value.id == "Ident") {
			value = macro $i{typer.exprs.Ident.nameIdent(stmt.value.name, false, true, info)};
		}
	}

	if (key == null)
		key = stmt.key == null ? macro _ : typer.exprs.Expr.typeExpr(stmt.key, info); // iterator int
	if (value == null)
		value = stmt.value == null ? macro _ : typer.exprs.Expr.typeExpr(stmt.value, info); // value of x[key]
	var body = typer.stmts.Block.typeBlockStmt(stmt.body, info, false);
	// both key and value
	if (assign) { // non var
		switch body.expr {
			case EBlock(exprs):
				if (stmt.value != null && (stmt.value.id != "Ident" || stmt.value.name != "_")) {
					value = HaxeAst.removeCoalAndCheckType(value);
					exprs.unshift(macro $value = __value__);
				}
				if (stmt.key != null && (stmt.key.id != "Ident" || stmt.key.name != "_")) {
					key = HaxeAst.removeCoalAndCheckType(key);
					exprs.unshift(macro $key = __key__);
				}
			default:
		}
	}
	x = typer.exprs.Expr.toGoType(x);
	if (assign) {
		key = macro __key__;
		value = macro __value__;
	}
	if (yieldArity >= 0) {
		return rangeOverFunction(x, [key, value], yieldArity, body, info);
	}
	if (intKind != null) {
		final counter = basic(intKind);
		final counterType = toComplexType(counter, info);
		final bindingType = stmt.key == null ? counter : typeof(stmt.key, info, false);
		final suffix = info.global.rangeCounter++;
		final indexName = "__rangeIndex" + suffix;
		final limitName = "__rangeLimit" + suffix;
		final index = macro $i{indexName};
		final limit = macro $i{limitName};
		final bound = typer.exprs.Expr.explicitConversion(xType, counter, x, info);
		final binding = switch key.expr {
			case EConst(CIdent(name)) if (name != "_"):
				final value = typer.exprs.Expr.explicitConversion(counter, bindingType, index, info);
				final type = toComplexType(bindingType, info);
				macro var $name:$type = $value;
			default:
				macro {};
		};
		return macro {
			final $limitName:$counterType = $bound;
			var $indexName:$counterType = 0;
			while ($index < $limit) {
				$binding;
				$index++;
				$body;
			}
		};
	}
	if (isChan) {
		return macro for ($key in $x) $body;
	}
	if (isArray) {
		return macro for ($key => $value in $x.__copy__()) $body;
	}
	return macro if ($x != null) for ($key => $value in $x) $body;
}

private function rangeOverFunction(iter:Expr, bindings:Array<Expr>, arity:Int, body:Expr, info:Info):Expr {
	// Runtime states: ready (0), stopped (1), returning (2), inside yield (3).
	final suffix = info.global.rangeCounter++;
	final stateName = "__rangeState" + suffix;
	final valueName = "__rangeReturn" + suffix;
	final state = macro $i{stateName};
	final result = macro $i{valueName};
	var hasReturn = false;
	var hasReturnValue = false;
	var deferOnReturn = false;

	function rewrite(e:Expr, nestedLoops:Int):Expr {
		if (e == null || e.expr == null)
			return e;
		return switch e.expr {
			case EFunction(_, _):
				e;
			case EFor({expr: EBinop(OpIn, _, {expr: EConst(CIdent("__deferstack__"))})}, _) if (info.global.deferBool):
				// Return lowering normally drains the function's defers here.
				// An iterator must finish its own cleanup before those run.
				deferOnReturn = true;
				macro {};
			case EFor(it, loop):
				toExpr(EFor(rewrite(it, nestedLoops), rewrite(loop, nestedLoops + 1)));
			case EWhile(cond, loop, normal):
				toExpr(EWhile(rewrite(cond, nestedLoops), rewrite(loop, nestedLoops + 1), normal));
			case EBreak if (nestedLoops == 0):
				macro { $state = 1; return false; };
			case EContinue if (nestedLoops == 0):
				macro { $state = 0; return true; };
			case EReturn(value):
				hasReturn = true;
				final save = if (value != null) {
					hasReturnValue = true;
					macro $result = ${rewrite(value, nestedLoops)};
				} else {
					macro {};
				};
				macro { $save; $state = 2; return false; };
			default:
				haxe.macro.ExprTools.map(e, child -> rewrite(child, nestedLoops));
		};
	}

	final args:Array<FunctionArg> = [
		for (i in 0...arity) {
			name: switch bindings[i].expr {
				case EConst(CIdent(name)) if (name != "_"): name;
				default: "__rangeIgnored" + i;
			}
		}
	];
	final loop = rewrite(body, 0);
	final callback = toExpr(EFunction(FAnonymous, {
		args: args,
		ret: macro :Bool,
		expr: macro {
			if ($state != 0)
				throw "invalid call to range iterator's yield function";
			$state = 3;
			@:mergeBlock $loop;
			$state = 0;
			return true;
		},
	}));
	final statements = [macro var $stateName = 0];
	if (hasReturnValue)
		statements.push(macro var $valueName:Dynamic = null);
	statements.push(macro $iter($callback));
	statements.push(macro if ($state == 3) throw "range iterator recovered a loop panic");
	if (hasReturn) {
		final finish = hasReturnValue ? macro return cast $result : macro return;
		final cleanup = deferOnReturn ? HaxeAst.typeDeferReturn(info, false) : macro {};
		statements.push(macro if ($state == 2) { $cleanup; $finish; });
	}
	statements.push(macro $state = 1);
	return macro $b{statements};
}
