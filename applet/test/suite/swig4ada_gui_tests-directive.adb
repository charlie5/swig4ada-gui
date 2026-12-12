with
     swig4ada_GUI.Directive,

     ada.Characters.latin_1,
     ada.Strings.unbounded;


package body swig4ada_GUI_Tests.Directive
is
   use
        Ahven,
        swig4ada_GUI.Directive,
        ada.Strings.unbounded;

   LF : constant Character := ada.Characters.latin_1.LF;



   procedure check (Found : in String;   Expected : in String)
   is
   begin
      assert (Found = Expected,   "'" & Found & "' should be '" & Expected & "' ... failed !");
   end check;



   function the_Item (Label : in String) return Item
   is
      use type Vector;

      all_Items : constant Vector := Directives & library_Files;
   begin
      for Each of all_Items
      loop
         if Each.Label = Label
         then
            return Each;
         end if;
      end loop;

      raise program_Error with "No item is labeled '" & Label & "'.";
   end the_Item;



   function Image (Label : in String;   Name : in String) return String
   --
   -- The text put in, with what is selected of it within [].
   --
   is
      the_Insertion : constant Insertion := filled (the_Item (Label), Name);
      Text          : constant String    := to_String (the_Insertion.Text);
   begin
      if the_Insertion.First = 0
      then
         return Text;
      end if;

      return   Text (Text'First            .. the_Insertion.First - 1) & "["
             & Text (the_Insertion.First   .. the_Insertion.Last)      & "]"
             & Text (the_Insertion.Last + 1 .. Text'Last);
   end Image;



   procedure Names_Test
   is
   begin
      check (Name_at ("%ignore Foo::bar;",             14),   "Foo::bar");
      check (Name_at ("int foo (int x);",                8),   "foo");          -- At its end.
      check (Name_at ("int foo (int x);",                5),   "foo");          -- At its start.
      check (Name_at ("std::vector<Bar> f ();",         14),   "Bar");
      check (Name_at ("::geo::Point p;",                 3),   "geo::Point");   -- From the outermost scope.
      check (Name_at ("~Foo ();",                        2),   "~Foo");
      check (Name_at ("Foo",                             4),   "Foo");
      check (Name_at ("Foo",                            10),   "Foo");          -- Past the end.

      check (Name_at ("",                                1),   "");
      check (Name_at ("a  b",                            3),   "");
      check (Name_at ("x = 42;",                         6),   "");
      check (Name_at ("%ignore Foo;",                    3),   "");             -- The word of a directive.
      check (Name_at ("#define FOO 1",                   3),   "");
      check (Name_at ("%include ""foo.h""",             11),   "");             -- A file.
      check (Name_at ("#include <foo.h>",               11),   "");
      check (Name_at ("   %import ""bar.h""",           13),   "");
   end Names_Test;



   procedure filled_Test
   is
   begin
      check (Image ("%ignore name;",             "Foo::bar"),     "%ignore Foo::bar;" & LF);
      check (Image ("%ignore name;",             ""),             "%ignore [name];" & LF);

      check (Image ("%rename (new_name) name;",  "Foo"),          "%rename ([new_name]) Foo;" & LF);
      check (Image ("%rename (new_name) name;",  ""),             "%rename ([new_name]) old_name;" & LF);

      check (Image ("%template (int_Vector) std::vector<int>;",   "geo::Point"),   "%template (Point_Vector) std::vector<geo::Point>;" & LF);
      check (Image ("%template (int_Vector) std::vector<int>;",   ""),             "%template ([int_Vector) std::vector<int]>;" & LF);

      check (Image ("%constant int NAME = 0;",   "MAX"),          "%constant int MAX = [0];" & LF);
      check (Image ("%extend Class { ... }",     "Shape"),        "%extend Shape" & LF & "{" & LF & "[   // The functions to add, with their code.]" & LF & "}" & LF);

      check (Image ("%include ""header.h""",     "Foo"),          "%include ""[header.h]""" & LF);     -- It takes no name.
      check (Image ("%inline %{ ... %}",         ""),             "%inline %{" & LF & "[// Declarations, with their code.]" & LF & "%}" & LF);
      check (Image ("%include <std_vector.i>",   ""),             "%include <std_vector.i>" & LF);
   end filled_Test;



   procedure Place_Test
   is
   begin
      assert (Place_for ("",                     1) = Within,   "A blank line ... failed !");
      assert (Place_for ("   ",                  2) = Within,   "Spaces ... failed !");
      assert (Place_for ("%include ""a.h""",     1) = Before,   "At the start ... failed !");
      assert (Place_for ("%include ""a.h""",     5) = Before,   "Within ... failed !");
      assert (Place_for ("%include ""a.h""",    15) = After,    "At the end ... failed !");
   end Place_Test;



   procedure Lists_Test
   --
   -- Each item can be shown and put in.
   --
   is
      type Lists is array (Positive range <>) of Vector;

      the_Lists : constant Lists := [Directives, library_Files];
      Names     : constant array (1 .. 2) of unbounded_String := [null_unbounded_String, to_unbounded_String ("Foo")];
   begin
      for the_List of the_Lists
      loop
         declare
            last_Group : Positive := 1;
         begin
            for Each of the_List
            loop
               declare
                  Label : constant String := to_String (Each.Label);
               begin
                  assert (Each.Group >= last_Group,                       "'" & Label & "' is out of its group ... failed !");
                  assert (Index (Each.Label,       [1 => LF]) = 0,        "'" & Label & "' is of one line ... failed !");
                  assert (Index (Each.Explanation, [1 => LF]) = 0,        "'" & Label & "' is explained on one line ... failed !");
                  assert (Length (Each.Explanation) in 10 .. 140,         "'" & Label & "' is explained briefly ... failed !");
                  assert ((Each.Example = "") = (Index (Each.Text, "@") = 0),   "'" & Label & "' takes a name if it has an example ... failed !");

                  for Name of Names
                  loop
                     declare
                        Selected : constant unbounded_String := (if Name = "" or else Each.Example = ""
                                                                 then Each.unnamed_Selected
                                                                 else Each.named_Selected);
                     begin
                        assert (Selected = "" or else filled (Each, to_String (Name)).First /= 0,
                                "'" & Label & "' has what it selects ... failed !");
                     end;
                  end loop;

                  last_Group := Each.Group;
               end;
            end loop;
         end;
      end loop;
   end Lists_Test;



   overriding
   procedure initialize (T : in out Test)
   is
   begin
      T.set_Name ("Directive Tests");

      Framework.add_test_Routine (T, Names_Test 'Access, "Names Test");
      Framework.add_test_Routine (T, filled_Test'Access, "filled Test");
      Framework.add_test_Routine (T, Place_Test 'Access, "Place Test");
      Framework.add_test_Routine (T, Lists_Test 'Access, "Lists Test");
   end initialize;


end swig4ada_GUI_Tests.Directive;
