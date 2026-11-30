package typer.exprs;
/**
 * selector expr translated
 * @param expr 
 * @param info 
 * @return MacroExpr
 * @see https://go.dev/ref/spec#Selectors
 */
function typeSelectorExpr(expr:GoAst.SelectorExpr, info:Info):MacroExpr { // EField
	expr.x = GoAst.escapeParensRaw(expr.x);
	final kind = selectorKind(expr);
	if (expr.sel.objPath != null && kind != GoAst.ObjKind.typ) {
		// Imports are scoped to a Go source file. The serialized object carries
		// its package even when merged files use the same name for two imports.
		final name = typer.exprs.Ident.nameIdent(expr.sel.name, false, false, info, false, false, expr.sel.objPath);
		return macro $i{name};
	}
	var selName = typer.exprs.Ident.nameIdent(expr.sel.name, false, false, info, false, true);
	var x = typer.exprs.Expr.typeExpr(expr.x, info);
	// Parens were stripped above, but Haxe binds the field tighter than the
	// operator, and the operator result drops the named type its methods need.
	if (expr.x.id == "UnaryExpr" || expr.x.id == "BinaryExpr") {
		final ct = toComplexType(typeof(expr.x, info, false), info);
		x = macro($x : $ct);
	}
	// if ident is type
	if (kind == GoAst.ObjKind.typ) {
		if (expr.x.id == "StarExpr")
			expr.x = expr.x.x;
		switch expr.x.id {
			case "Ident":
				x = selectorXIdent(x, expr, info);
			case "SelectorExpr":
				x = selectorXSelector(x, expr, info);
			default:
				throw info.panic() + "expr id: " + expr.x.id;
		}
	}
	switch x.expr {
		case EConst(CIdent(s)) if (s.indexOf(".") != -1):
			// special import prefix
			if (s.substr(0, 2) == "..") {
				s = s.substr(2);
				var exists = false;
				for (imp in info.data.imports) {
					if (s == imp.path.join(".")) {
						exists = true;
						break;
					}
				}
				if (!exists) {
					if (!StringTools.endsWith(toGoPath(info.global.path), "_test")) {
						info.data.imports.push({
							path: s.split("."),
							doc: "",
							alias: "",
						});
					}
				}
				x = macro $i{s + "_" + selName.toLowerCase()};
			}
		default:
	}
	var typeX = typeof(expr.x, info, false);
	if (isPointer(typeX)) {
		if (!GoAst.isClass(expr.x, info)) {
			if (expr.recv == null) {
				x = macro $x.value;
			} else {
				final elem = getElem(typeX);
				switch elem {
					case named(path, methods, type, alias, params):
						var recvPointerBool = false;
						for (method in methods) {
							if (method.name != selName)
								continue;
							recvPointerBool = isRef(method.recv.get());
							break;
						}
						if (!recvPointerBool) {
							x = macro $x.value;
						} else {
							final ct = toComplexType(named(path, methods, type, alias, params), info);
							addPointerSuffix(ct, info);
							x = macro($x : $ct);
						}
					default:
				}
			}
		}
	} else {
		if (!GoAst.isClass(expr.x, info)) {
			switch typeX {
				case named(path, methods, type, alias, params):
					var recvPointerBool = false;
					for (method in methods) {
						if (method.name != selName)
							continue;
						recvPointerBool = isRef(method.recv.get());
						break;
					}
					if (recvPointerBool) {
						final ct = toComplexType(named(path, methods, type, alias, params), info);
						addPointerSuffix(ct, info);
						if (!isRefValue(type)) {
							x = macro(go.Go.pointer($x) : $ct);
						} else {
							x = macro $x;
						}
					}
				case refType(_.get() => elem):
					switch elem {
						case named(path, methods, type, alias, params):
							var recvPointerBool = false;
							for (method in methods) {
								if (method.name != selName)
									continue;
								recvPointerBool = isRef(method.recv.get());
								break;
							}
							if (!recvPointerBool) {
								if (expr.x.id != "CallExpr")
									x = macro(@:checkr $x ?? throw "null pointer dereference");
							} else {
								final ct = toComplexType(named(path, methods, type, alias, params), info);
								addPointerSuffix(ct, info);
								if (!isRefValue(type)) {
									x = macro(go.Go.pointer($x) : $ct);
								} else {
									x = macro $x;
								}
							}
						default:
					}
				default:
			}
		}
	}
	if (expr.embeddedFields != null) {
		var path = "";
		for (goName in expr.embeddedFields) {
			final fieldName = formatHaxeFieldName(goName, info);
			final field = Lambda.find(getStructFields(typeX, []), field -> field.name == fieldName);
			path += fieldName + ".";
			if (field != null) {
				typeX = field.type.get();
				if (isPointer(typeX))
					path += "value.";
			} else {
				typeX = null;
			}
		}
		selName = path + selName;
	} else {
		// Selectors synthesized after Go type checking lack a promotion path.
		selName = promotedSelector(typeX, selName);
	}
	return macro $x.$selName;
}

function promotedSelector(type:GoType, name:String):String {
	var level = [{type: type, path: ""}];
	final visited = new Map<String, Bool>();
	for (_ in 0...20) {
		final next = [];
		for (entry in level) {
			var receiver = entry.type;
			if (isPointer(receiver) || isRef(receiver))
				receiver = getElem(receiver);
			switch receiver {
				case named(path, _, _, _, _):
					if (visited.exists(path))
						continue;
					visited[path] = true;
				default:
			}
			final methods = [];
			final fields = getStructFields(entry.type, methods);
			if (methods.contains(name))
				continue;
			for (field in fields) {
				if (field.name == name)
					return entry.path + name;
			}
			for (field in fields) {
				if (!field.embedded)
					continue;
				final fieldType = field.type.get();
				final suffix = isPointer(fieldType) ? ".value." : ".";
				next.push({type: fieldType, path: entry.path + field.name + suffix});
			}
		}
		if (next.length == 0)
			break;
		level = next;
	}
	return name;
}

function selectorXIdent(x:MacroExpr, expr:GoAst.SelectorExpr, info:Info):MacroExpr {
	final exprX:GoAst.Ident = expr.x;
	exprX.name = removeSpecialIdentPrefix(exprX.name);
	x = macro @:selector_x_ident $i{splitDepFullPathName(className(exprX.name, info) + "_static_extension", info)};
	final t = typeof(expr, info, false);
	if (t != null) {
		switch t {
			case signature(_, _, _, _.get() => recv, _) if (recv != null):
				var t = switch recv {
					case _var(_, _.get() => t):
						t;
					default:
						recv;
				}
				if (isPointer(t) || isRef(t))
					t = getElem(t);
				final ct = toComplexType(t, info);
				if (ct != null) {
					switch ct {
						case TPath(p):
							if (p.pack.length == 0) {
								p.pack = p.name.split(".");
								p.name = p.pack.pop();
							}
							final lastPack = p.pack.pop();
							final isLocal = io.Path.isPackLocal(p.pack, info);
							if (info.data.isMain) {
								p.pack.push(lastPack);
							/*}else if (isLocal) {*/

							}else {
								p.pack.push(lastPack + "_static_extension");
							}
							p.name += "_static_extension";
							x = macro @:selector_x_ident2 $p{p.pack.concat([p.name])};
						default:
					}
				}
			default:
		}
	}
	return x;
}

function selectorXSelector(x:MacroExpr, expr:GoAst.SelectorExpr, info:Info):MacroExpr {
	var exprX:GoAst.SelectorExpr = expr.x;
	final xType = typeExprType(exprX, info);
	switch xType {
		case TPath(p):
			if (p.pack.length == 0) {
				p.pack = p.name.split(".");
				p.name = p.pack.pop();
			}
			final lastPack = p.pack.pop();
			final isLocal = io.Path.isPackLocal(p.pack, info);
			if (!info.data.isMain || !isLocal) {
				p.pack.push(lastPack + "_static_extension");
			}
			p.name += "_static_extension";
			x = macro @:selector_x_selector $p{p.pack.concat([p.name])};
		default:
	}
	return x;
}

function selectorKind(expr:GoAst.SelectorExpr):GoAst.ObjKind {
	return switch expr.x.id {
		case "StarExpr":
			if (expr.x.x.id == "Ident") {
				expr.x.x.kind;
			} else if (expr.x.x.id == "SelectorExpr") {
				expr.x.x.sel.kind;
			} else {
				-1;
			}
		case "SelectorExpr":
			if (expr.x.sel.id == "Ident") {
				expr.x.sel.kind;
			} else {
				-1;
			}
		case "Ident":
			expr.x.kind;
		default:
			-1;
	}
}

/**
 * functionName:ident is used to keep track of what ident are tied to a function
 */
function removeSpecialIdentPrefix(s:String):String {
	return s.substr(s.indexOf(":") + 1);
}
