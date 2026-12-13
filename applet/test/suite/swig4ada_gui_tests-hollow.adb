with
     swig4ada_GUI.Declaration,
     swig4ada_GUI.Filenames,
     swig4ada_GUI.Hollow,

     ada.Characters.latin_1,
     ada.Strings.unbounded;


package body swig4ada_GUI_Tests.Hollow
is
   use
        Ahven,
        swig4ada_GUI.Hollow,
        ada.Strings.unbounded;

   LF : constant String := [1 => ada.Characters.latin_1.LF];


   -- As swig4ada writes the specs of 'pen.h', whose 'types.h' is imported, but for comments and
   -- the lines which have nothing to do with the tests.
   --
   root_Spec    : constant String :=   "with Interfaces.C;"                                                                        & LF
                                     & "package m is"                                                                              & LF
                                     & "   type colour is ( nil);"                                                                 & LF
                                     & "   for colour use ( nil => 0);"                                                            & LF
                                     & "   pragma Convention (C, colour);"                                                         & LF
                                     & "   type colour_array is array (interfaces.C.Size_t range <>) of aliased m.colour;"         & LF
                                     & "   type unused_e is ( nil);"                                                               & LF     -- Which nothing uses,
                                     & "   type size is (   SMALL,"                                                                & LF     -- and one with literals,
                                     & "   LARGE);"                                                                                & LF     -- of an included header.
                                     & "end m;"                                                                                    & LF;

   point_Spec   : constant String :=   "package m.point is"                                                                        & LF
                                     & "type Item is "                                                                             & LF
                                     & "      record"                                                                              & LF
                                     & "          null;"                                                                           & LF
                                     & "      end record;"                                                                         & LF
                                     & "   type Item_Array is array (interfaces.C.Size_t range <>) of aliased m.point.Item;"       & LF
                                     & "   package C_Pointers is new interfaces.c.Pointers (Index   => interfaces.c.size_t,"       & LF
                                     & "                                                    Element => m.point.Item,"              & LF
                                     & "                                                    element_Array      => m.point.Item_Array," & LF
                                     & "                                                    default_Terminator => (others => <>));" & LF
                                     & "subtype Pointer is C_Pointers.Pointer;"                                                    & LF
                                     & "   function  construct return m.point.Item;"                                               & LF     -- Of its own package.
                                     & "end m.point;"                                                                              & LF;

   only_Spec    : constant String :=   "package m.only_ptr is"                                                                     & LF     -- Used by a pointer alone.
                                     & "type Item is "                                                                             & LF
                                     & "      record"                                                                              & LF
                                     & "          null;"                                                                           & LF
                                     & "      end record;"                                                                         & LF
                                     & "end m.only_ptr;"                                                                           & LF;

   pen_Spec     : constant String :=   "with m.point;"                                                                             & LF
                                     & "package m.pen is"                                                                          & LF
                                     & "type Item is "                                                                             & LF
                                     & "      record"                                                                              & LF
                                     & "         c : aliased m.colour;"                                                            & LF
                                     & "         -- d : aliased m.colour;"                                                         & LF     -- A comment.
                                     & "         the_at : aliased m.point.Item;"                                                   & LF
                                     & "         p : access m.only_ptr.Item;"                                                      & LF
                                     & "         pts : aliased m.point.Item_Array (0 .. 1);"                                       & LF
                                     & "         cs : aliased m.colour_array (0 .. 2);"                                            & LF
                                     & "         z : aliased m.size;"                                                              & LF
                                     & "      end record;"                                                                         & LF
                                     & "   type Item_Array is array (interfaces.C.Size_t range <>) of aliased m.pen.Item;"         & LF
                                     & "end m.pen;"                                                                                & LF;

   binding_Spec : constant String :=   "package m.Binding is"                                                                      & LF
                                     & "   function  pen_colour (p : in m.pen.Pointer) return m.colour;"                           & LF
                                     & "   procedure pen_set (p : in m.pen.Pointer;"                                               & LF
                                     & "c : in m.colour);"                                                                         & LF
                                     & "   procedure pen_status (the_out : in m.Pointers.colour_Pointer);"                         & LF
                                     & "   function  pen_at (p : in m.pen.Pointer) return m.point.Item;"                           & LF
                                     & "   procedure pen_both (pp : in m.pointer_Pointers.colour_Pointer_Pointer);"                & LF
                                     & "   function  pen_new return m.pen.Item;"                                                   & LF     -- Of no empty record.
                                     & "   procedure pen_ptr (p : in m.only_ptr.Pointer;"                                          & LF
                                     & "                      q : access constant m.point.Item);"                                  & LF
                                     & "private"                                                                                   & LF
                                     & "   procedure hidden (c : in m.colour);"                                                    & LF     -- Not of the visible part.
                                     & "   pragma Import (C, pen_colour, ""Ada_pen_colour"");"                                     & LF
                                     & "end m.Binding;"                                                                            & LF;

   the_Specs : constant swig4ada_GUI.Filenames.Vector := [root_Spec, point_Spec, only_Spec, pen_Spec, binding_Spec];

   types_H : constant String :=   "enum colour { RED = 1, GREEN = 3 };"                  & LF
                                & "typedef enum { UNUSED_A } unused_e;"                  & LF
                                & "struct point { int x, y; };"                          & LF
                                & "struct only_ptr { int a; };"                          & LF;



   function Image (Types : in Empty_Vectors.Vector) return String
   --
   -- As 'm.colour:m.pen.c,m.Binding.pen_colour|', of each type with its users.
   --
   is
      Result : unbounded_String;
   begin
      for Each of Types
      loop
         append (Result, Each.Name & (if Each.is_Enumeration then "=" else ":"));

         for User of Each.Users
         loop
            append (Result, User & ",");
         end loop;

         Result := to_unbounded_String (Slice (Result, 1, Length (Result) - 1) & "|");
      end loop;

      return to_String (Result);
   end Image;



   procedure check (Actual : in String;   Expected : in String)
   is
   begin
      assert (Actual = Expected,   "'" & Actual & "' should be '" & Expected & "' ... failed !");
   end check;



   procedure Empty_Types_Test
   --
   -- An enumeration is used by a member, a parameter or a result, of its type or of a pointer
   -- to it, and a structure by its type alone, or an array of it.
   --
   is
   begin
      check (Image (Empty_Types (the_Specs)),
               "m.colour=m.pen.c,m.pen.cs,m.Binding.pen_colour,m.Binding.pen_set,m.Binding.pen_status,m.Binding.pen_both|"
             & "m.point.Item:m.pen.the_at,m.pen.pts,m.Binding.pen_at|");

      check (Image (Empty_Types ([root_Spec, point_Spec])),   "");     -- Of none which is used.
      check (Image (Empty_Types ([pen_Spec,  binding_Spec])), "");     -- Of none which is empty.

      declare
         Q    : constant String :=   "package m.q is"                    & LF
                                   & "type Item is "                     & LF
                                   & "      record"                      & LF
                                   & "         a : aliased int;"         & LF
                                   & "      end record;"                 & LF
                                   & "   type Pad is"                    & LF     -- An empty record which is not of the class.
                                   & "      record"                      & LF
                                   & "          null;"                   & LF
                                   & "      end record;"                 & LF
                                   & "end m.q;"                          & LF;
         Bind : constant String :=   "package m.Binding is"              & LF
                                   & "   function  f return m.q.Item;"   & LF
                                   & "end m.Binding;"                    & LF;
      begin
         check (Image (Empty_Types ([Q, Bind])), "");
      end;
   end Empty_Types_Test;



   procedure CPP_Test
   --
   -- A class is 'tagged limited', of a size of its own, and an enumeration may be in it. A use
   -- names a package which has the name of another by 'standard'.
   --
   is
      Shape : constant String :=   "package m.Shape is"                                              & LF
                                 & "type Item is  tagged limited"                                    & LF
                                 & "      record"                                                    & LF
                                 & "          null;"                                                 & LF
                                 & "      end record;"                                               & LF
                                 & "   for Item'Size use 8;"                                         & LF
                                 & "   type Kind is ( nil);"                                         & LF
                                 & "subtype Kind_Pointer is C_Kind_Pointers.Pointer;"                & LF
                                 & "end m.Shape;"                                                    & LF;
      Pen   : constant String :=   "package m.Pen is"                                                & LF
                                 & "type Item is "                                                   & LF
                                 & "      record"                                                    & LF
                                 & "         m : aliased standard.m.Shape.Kind;"                     & LF
                                 & "      end record;"                                               & LF
                                 & "   function  construct  return m.Pen.Item;"                      & LF
                                 & "   overriding procedure paint (Self : in out m.Pen.Item;"        & LF
                                 & "                               k    : in     m.Shape.Kind);"     & LF
                                 & "end m.Pen;"                                                      & LF;
      Bind  : constant String :=   "package m.Binding is"                                            & LF
                                 & "   procedure draw (s : in m.Shape.Pointer;"                      & LF
                                 & "to : in m.Shape.Item'Class);"                                    & LF
                                 & "   function  kind_of (s : access all m.Shape.Item'Class) return m.Shape.Kind_Pointer;" & LF
                                 & "end m.Binding;"                                                  & LF;
   begin
      check (Image (Empty_Types ([Shape, Pen, Bind])),
             "m.Shape.Item:m.Binding.draw|m.Shape.Kind=m.Pen.m,m.Pen.paint,m.Binding.kind_of|");
   end CPP_Test;



   procedure Messages_Test
   is
      use swig4ada_GUI.Declaration;

      Types : constant Empty_Vectors.Vector := Empty_Types (the_Specs);


      function to_Import (Line : in Positive;   Name : in String;   Text : in String;   is_CPP : in Boolean := False) return Import
      is (Line, to_unbounded_String (Name), Contents (Text, is_CPP));

   begin
      check (Messages ("m.i", [to_Import (5, "types.h", types_H)], Types),
               "m.i:5: The %import of types.h binds colour with no literal but nil and point with no members, "
             & "though the binding uses them: m.Binding.pen_at, m.Binding.pen_both, m.Binding.pen_colour, m.Binding.pen_set and 5 more." & LF);

      check (Messages ("m.i", [to_Import (3, "other.h",   "struct other { int a; };"),     -- Which declares none of them,
                               to_Import (4, "colour.h",  "enum colour { RED };"),
                               to_Import (5, "types.h",   types_H)],                       -- which tells of the rest alone.
                       Types),
               "m.i:4: The %import of colour.h binds colour with no literal but nil, "
             & "though the binding uses it: m.Binding.pen_both, m.Binding.pen_colour, m.Binding.pen_set, m.Binding.pen_status and 2 more." & LF
             & "m.i:5: The %import of types.h binds point with no members, though the binding uses it: m.Binding.pen_at, m.pen.pts and m.pen.the_at." & LF);

      check (Messages ("m.i", [to_Import (5, "types.h", "struct point { int x, y; };" & LF & "enum colour { RED };")], Types),     -- The enumerations first.
               "m.i:5: The %import of types.h binds colour with no literal but nil and point with no members, "
             & "though the binding uses them: m.Binding.pen_at, m.Binding.pen_both, m.Binding.pen_colour, m.Binding.pen_set and 5 more." & LF);

      check (Messages ("m.i", [to_Import (2, "point.h", "struct point { void f (); };", is_CPP => True)], Types),     -- Of no data members,
             "");                                                                                                   -- which an '%include' binds empty too.
      check (Messages ("m.i", [], Types), "");

      check (Messages ("m.i", [to_Import (3, "a.h", "enum colour { RED };"),           -- Of a type which two headers declare, the first tells.
                               to_Import (4, "b.h", "enum colour { RED };")],
                       Types),
             "m.i:3: The %import of a.h binds colour with no literal but nil, "
           & "though the binding uses it: m.Binding.pen_both, m.Binding.pen_colour, m.Binding.pen_set, m.Binding.pen_status and 2 more." & LF);

      check (Messages ("m.i", [to_Import (3, "a.h", "struct point { int x, y; };"),
                               to_Import (4, "b.h", "struct point { int x, y; };")],
                       Types),
             "m.i:3: The %import of a.h binds point with no members, though the binding uses it: m.Binding.pen_at, m.pen.pts and m.pen.the_at." & LF);

      check (Messages ("m.i", [to_Import (5, "types.h", "enum Item { X };" & LF & "struct point { int x, y; };")], Types),     -- A record is not an enumeration,
             "m.i:5: The %import of types.h binds point with no members, though the binding uses it: m.Binding.pen_at, m.pen.pts and m.pen.the_at." & LF);     -- though named alike.

      declare
         Shape : constant String :=   "package m.Shape is"                  & LF
                                    & "   type Kind is ( nil);"             & LF
                                    & "end m.Shape;"                        & LF;
         Pen   : constant String :=   "package m.Binding is"                & LF
                                    & "   function  f return m.Shape.Kind;" & LF
                                    & "end m.Binding;"                      & LF;
         Entity : constant String :=   "package tree_c.a_xmlEntity is"     & LF
                                     & "type Item is "                      & LF
                                     & "      record"                       & LF
                                     & "          null;"                    & LF
                                     & "      end record;"                  & LF
                                     & "end tree_c.a_xmlEntity;"            & LF;
         Node   : constant String :=   "package tree_c.Binding is"          & LF
                                     & "   procedure g (e : in tree_c.a_xmlEntity.Item);" & LF
                                     & "end tree_c.Binding;"                & LF;
      begin
         check (Messages ("m.i", [to_Import (7, "shapes.hpp", "namespace geo { class Shape { public: enum Kind { A }; int sides; }; }", is_CPP => True)],
                          Empty_Types ([Shape, Pen])),
                "m.i:7: The %import of shapes.hpp binds geo::Shape::Kind with no literal but nil, though the binding uses it: m.Binding.f." & LF);     -- By its class.

         check (Messages ("tree.i", [to_Import (2, "libxml/entities.h", "struct _xmlEntity { int type; };")],
                          Empty_Types ([Entity, Node])),
                "tree.i:2: The %import of libxml/entities.h binds _xmlEntity with no members, though the binding uses it: tree_c.Binding.g." & LF);     -- As swig4ada names it.
      end;

      declare
         Four : constant String :=   "package m is"                                                         & LF
                                   & "   type a is ( nil);"                                                 & LF
                                   & "   type b is ( nil);"                                                 & LF
                                   & "   type c is ( nil);"                                                 & LF
                                   & "   type d is ( nil);"                                                 & LF
                                   & "end m;"                                                               & LF;
         Uses : constant String :=   "package m.Binding is"                                                 & LF
                                   & "   procedure f (w : in m.a;   x : in m.b;   y : in m.c;   z : in m.d);" & LF
                                   & "end m.Binding;"                                                       & LF;
      begin
         check (Messages ("m.i", [to_Import (2, "abcd.h", "enum a { A }; enum b { B }; enum c { C }; enum d { D };")],
                          Empty_Types ([Four, Uses])),
                "m.i:2: The %import of abcd.h binds a with no literal but nil, b with no literal but nil, c with no literal but nil and 1 more, "     -- Three at most.
              & "though the binding uses them: m.Binding.f." & LF);
      end;
   end Messages_Test;



   procedure imported_Name_Test
   is
   begin
      check (imported_Name ("m.i:5: The %import of types.h binds point with no members, though the binding uses it: m.pen.the_at."),         "types.h");
      check (imported_Name ("m.i:4: The %import of sys/colour.h binds colour with no literal but nil, though the binding uses it: m.pen.c."), "sys/colour.h");
      check (imported_Name ("m.i:4: The %import of colour.h binds colour."),                                                                 "");     -- Not of a message of Messages,
      check (imported_Name ("m.i:4: The %import of a b binds colour, though the binding uses it: m.pen.c."),                                "");
      check (imported_Name ("pen.h:3: Warning 861: Unable to bind the function 'f'."),                                                      "");
      check (imported_Name (""),                                                                                                             "");
      check (imported_Name ("abcdefghijklmnopq binds x, though the binding uses y."),                                                       "");
   end imported_Name_Test;



   overriding
   procedure initialize (T : in out Test)
   is
   begin
      T.set_Name ("Hollow Tests");

      Framework.add_test_Routine (T, Empty_Types_Test  'Access, "Empty Types Test");
      Framework.add_test_Routine (T, CPP_Test          'Access, "C++ Test");
      Framework.add_test_Routine (T, Messages_Test     'Access, "Messages Test");
      Framework.add_test_Routine (T, imported_Name_Test'Access, "imported Name Test");
   end initialize;


end swig4ada_GUI_Tests.Hollow;
