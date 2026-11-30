package typer.stmts;
/**
 * increment decrement statement
 * @param stmt 
 * @param info 
 * @return MacroExpr
 * @see https://go.dev/ref/spec#IncDec_statements
 */
function typeIncDecStmt(stmt:GoAst.IncDecStmt, info:Info):MacroExpr {
	var x = typer.exprs.Expr.typeExpr(stmt.x, info);
	x = HaxeAst.escapeParens(x);
	var t = typeof(stmt.x, info, false);
	function setTok(x:Expr) {
		switch getUnderlying(getVar(t)) {
			case basic(int64_kind | uint64_kind):
				// Haxe's ++/-- on a property requires Int. Go statements can
				// use the equivalent compound assignment without that restriction.
				final one = typer.exprs.Expr.explicitConversion(basic(int_kind), t, macro (1 : go.GoInt), info);
				return stmt.tok == INC ? macro $x += $one : macro $x -= $one;
			default:
		}
		return switch stmt.tok {
			case INC: return (macro $x++);
			case DEC: return (macro $x--);
			default:
				throw info.panic() + "unknown IncDec token: " + stmt.tok;
				null;
		}
	}
	switch HaxeAst.escapeParens(x).expr {
		case ETernary(econd, eif, _):
			x = macro if ($econd) $eif;
		case EBinop(OpNullCoal, e1, e2):
			return macro(@:typeIncDecStmt_escapeParens ${e1} != null ? ${setTok(e1)} : ${e2});
		default:
	}
	return setTok(x);
}
