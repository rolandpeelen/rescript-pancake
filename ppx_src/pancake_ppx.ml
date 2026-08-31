open Ppxlib

let annotation_name = "pancake"
let longident ~loc value = { loc; txt = Longident.parse value }

let expression_ident ~loc value =
  Ast_builder.Default.pexp_ident ~loc (longident ~loc value)

let expression_function ~loc ~arity expression =
  let arity_attribute =
    Ast_helper.Attr.mk { loc; txt = "res.arity" }
      (PStr
         [
           Ast_helper.Str.eval
             (Ast_helper.Exp.constant (Ast_helper.Const.int arity));
         ])
  in
  Ast_helper.Exp.construct ~attrs:[ arity_attribute ]
    { loc; txt = Lident "Function$" }
    (Some expression)

let function_type ~loc ~arity arrow_type =
  let arity = "Has_arity" ^ string_of_int arity in
  Ast_helper.Typ.constr ~loc
    { loc; txt = Lident "function$" }
    [
      arrow_type;
      Ast_helper.Typ.variant
        [ Ast_helper.Rf.tag { loc; txt = arity } true [] ]
        Closed None;
    ]

let has_pancake_attribute attributes =
  List.exists
    (fun attribute -> String.equal attribute.attr_name.txt annotation_name)
    attributes

let duplicate_pancake_attribute attributes =
  List.fold_left
    (fun count attribute ->
      if String.equal attribute.attr_name.txt annotation_name then count + 1
      else count)
    0 attributes
  > 1

let field_lens ~type_name ~field_count field =
  let loc = field.pld_loc in
  let open Ast_builder.Default in
  let field_name = field.pld_name.txt in
  let values = expression_ident ~loc "values" in
  let value = expression_ident ~loc "value" in
  let parent = expression_ident ~loc "parent" in
  let field_identifier = longident ~loc field_name in
  let setter_record =
    pexp_record ~loc
      [ (field_identifier, value) ]
      (if field_count > 1 then Some values else None)
  in
  let setter =
    pexp_fun ~loc Nolabel None
      (ppat_var ~loc { loc; txt = "value" })
      (pexp_fun ~loc Nolabel None
         (ppat_var ~loc { loc; txt = "values" })
         setter_record)
    |> expression_function ~loc ~arity:2
  in
  let getter =
    pexp_fun ~loc Nolabel None
      (ppat_var ~loc { loc; txt = "values" })
      (pexp_field ~loc values field_identifier)
    |> expression_function ~loc ~arity:1
  in
  let path =
    pexp_construct ~loc (longident ~loc "Some") (Some (estring ~loc field_name))
  in
  let inner =
    pexp_record ~loc
      [
        (longident ~loc "path", path);
        (longident ~loc "get", getter);
        (longident ~loc "set", setter);
      ]
      None
  in
  let body =
    pexp_apply ~loc
      (expression_ident ~loc "Pancake.Lens.compose")
      [ (Nolabel, parent); (Nolabel, inner) ]
  in
  let expression =
    pexp_fun ~loc Nolabel None (ppat_var ~loc { loc; txt = "parent" }) body
    |> expression_function ~loc ~arity:1
  in
  let root_type = ptyp_var ~loc "root" in
  let record_type = ptyp_constr ~loc (longident ~loc type_name) [] in
  let lens_type focus =
    ptyp_constr ~loc (longident ~loc "Pancake.Lens.t") [ root_type; focus ]
  in
  let composition_type =
    ptyp_arrow ~loc Nolabel (lens_type record_type) (lens_type field.pld_type)
    |> function_type ~loc ~arity:1
  in
  let lens_name = type_name ^ String.capitalize_ascii field_name ^ "Lens" in
  let pattern =
    ppat_constraint ~loc
      (ppat_var ~loc { loc; txt = lens_name })
      composition_type
  in
  pstr_value ~loc Nonrecursive
    [ value_binding ~loc ~pat:pattern ~expr:expression ]

let lenses_for_declaration declaration =
  let attributes = declaration.ptype_attributes in
  if duplicate_pancake_attribute attributes then
    Location.raise_errorf ~loc:declaration.ptype_loc
      "Too many occurrences of the \"pancake\" attribute"
  else if not (has_pancake_attribute attributes) then []
  else
    match (declaration.ptype_manifest, declaration.ptype_kind) with
    | None, Ptype_abstract ->
        Location.raise_errorf ~loc:declaration.ptype_loc
          "Can't generate lenses for an unspecified type"
    | None, Ptype_record fields ->
        let field_count = List.length fields in
        List.map
          (field_lens ~type_name:declaration.ptype_name.txt ~field_count)
          fields
    | _ ->
        Location.raise_errorf ~loc:declaration.ptype_loc
          "This type is not handled by rescript-pancake"

class mapper =
  object (self)
    inherit Ast_traverse.map

    method! structure structure =
      List.concat_map
        (fun structure_item ->
          let mapped_item = self#structure_item structure_item in
          match structure_item.pstr_desc with
          | Pstr_type (_, declarations) ->
              mapped_item :: List.concat_map lenses_for_declaration declarations
          | _ -> [ mapped_item ])
        structure
  end

let impl structure = (new mapper)#structure structure
let () = Driver.register_transformation ~impl "pancake"
