with
     swig4ada_GUI.Search,

     ada.Characters.latin_1,
     ada.Strings.fixed,
     ada.Strings.UTF_Encoding,
     ada.Strings.unbounded,
     ada.unchecked_Deallocation;


package body swig4ada_GUI_Tests.Search
is
   use
        Ahven,
        swig4ada_GUI.Search,
        ada.Strings.unbounded;

   LF : constant Character := ada.Characters.latin_1.LF;

   e_Acute       : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);     -- 'é', in UTF-8,
   capital_Acute : constant String := Character'Val (16#C3#) & Character'Val (16#89#);     -- and 'É'.



   function Image (the_Matches : in Match_Vector) return String
   --
   -- Each match, as its offset and its length, as '4+3'.
   --
   is
      use
           ada.Strings,
           ada.Strings.fixed;

      Result : unbounded_String;
   begin
      for Each of the_Matches
      loop
         append (Result, (if Result = "" then "" else " ") & trim (Each.Offset'Image, Left) & "+" & trim (Each.Length'Image, Left));
      end loop;

      return to_String (Result);
   end Image;



   procedure check (Text     : in String;   Pattern    : in String;
                    Expected : in String;   match_Case : in Boolean := True)
   is
      Found : constant String := Image (Matches_in (Text, Pattern, match_Case));
   begin
      assert (Found = Expected,   "'" & Found & "' should be '" & Expected & "', of '" & Pattern & "' ... failed !");
   end check;



   procedure Matches_Test
   is
   begin
      check ("%ignore foo;" & LF & "%ignore bar;",   "%ignore",   "0+7 13+7");
      check ("%ignore foo;",                         "foo;",      "8+4");
      check ("%ignore foo;",                         "baz",       "");
      check ("%ignore foo;",                         "",          "");     -- Nothing is sought.
      check ("",                                     "foo",       "");
      check ("fo",                                   "foo",       "");     -- Longer than the text.
      check ("aaaaa",                                "aa",        "0+2 2+2");     -- None overlaps the one before.
   end Matches_Test;



   procedure Characters_Test
   --
   -- Places are counted in characters, as Gtk counts them, not in bytes.
   --
   is
   begin
      check (e_Acute & " = " & e_Acute & "t" & e_Acute,   e_Acute,             "0+1 4+1 6+1");
      check ("// " & e_Acute & "t" & e_Acute & LF & "%ignore f;",   "%ignore",   "7+7");
      check (e_Acute & "t" & e_Acute,                      "t" & e_Acute,        "1+2");

      -- The mark of the order of bytes, which some editors begin a file of UTF-8 with, is a
      -- character to Gtk.
      --
      check (ada.Strings.UTF_Encoding.BOM_8 & "%module foo",   "foo",   "9+3");
   end Characters_Test;



   procedure Case_Test
   is
   begin
      check ("Foo foo FOO",   "foo",   "4+3");
      check ("Foo foo FOO",   "foo",   "0+3 4+3 8+3",   match_Case => False);
      check ("Foo foo FOO",   "FoO",   "0+3 4+3 8+3",   match_Case => False);

      check (capital_Acute & "cole " & e_Acute & "cole",   e_Acute & "cole",   "6+5");
      check (capital_Acute & "cole " & e_Acute & "cole",   e_Acute & "cole",   "0+5 6+5",   match_Case => False);     -- Not only of ASCII.
   end Case_Test;



   procedure Large_Test
   --
   -- A text which is larger than the stack, as a header may be (simdjson.h is of 11 MB), is
   -- searched without a copy of it.
   --
   is
      type String_Access is access String;
      procedure free is new ada.unchecked_Deallocation (String, String_Access);

      Size : constant := 20_000_000;
      Big  :          String_Access := new String' (1 .. Size => 'x');
   begin
      Big (Size - 4 .. Size) := e_Acute & "Foo";     -- The 'é' is of two bytes, so the 'F' is at the offset Size - 4.

      declare
         Exact  : constant String := Image (Matches_in (Big.all, "foo", match_Case => True));
         Folded : constant String := Image (Matches_in (Big.all, "foo", match_Case => False));
      begin
         free (Big);

         assert (Exact  = "",             "'" & Exact  & "' should be none ... failed !");
         assert (Folded = "19999996+3",   "'" & Folded & "' should be '19999996+3' ... failed !");
      end;
   end Large_Test;



   procedure Order_Test
   --
   -- Of going from one match to the next, or to the one before.
   --
   is
      the_Matches : constant Match_Vector := Matches_in ("a.a.a", "a", match_Case => True);     -- At 0, 2 and 4.
      None        :          Match_Vector;
   begin
      assert (following (the_Matches, From => 0) = 1,   "the first, from the start ... failed !");
      assert (following (the_Matches, From => 1) = 2,   "the second, from after the first ... failed !");
      assert (following (the_Matches, From => 2) = 2,   "the second, from where it begins ... failed !");
      assert (following (the_Matches, From => 5) = 1,   "the first again, from after the last ... failed !");

      assert (preceding (the_Matches, Before => 4) = 2,   "the second, before the third ... failed !");
      assert (preceding (the_Matches, Before => 5) = 3,   "the last, before the end ... failed !");
      assert (preceding (the_Matches, Before => 0) = 3,   "the last again, before the first ... failed !");

      assert (following (None, From   => 0) = 0,   "no match follows ... failed !");
      assert (preceding (None, Before => 9) = 0,   "no match precedes ... failed !");

      assert (first_at (the_Matches, From => 0) = 1,   "the first is at the start ... failed !");
      assert (first_at (the_Matches, From => 1) = 2,   "the second is after the first ... failed !");
      assert (first_at (the_Matches, From => 2) = 2,   "the second is where it begins ... failed !");
      assert (first_at (the_Matches, From => 3) = 3,   "the third is after the second ... failed !");
      assert (first_at (the_Matches, From => 5) = 4,   "none is after the last, and it does not wrap around ... failed !");
      assert (first_at (None,        From => 0) = 1,   "none is in no matches ... failed !");

      assert (index_of (the_Matches, Offset => 2, Length => 1) = 2,   "the second is selected ... failed !");
      assert (index_of (the_Matches, Offset => 2, Length => 2) = 0,   "a selection which is longer is no match ... failed !");
      assert (index_of (the_Matches, Offset => 1, Length => 1) = 0,   "a selection elsewhere is no match ... failed !");
   end Order_Test;



   overriding
   procedure initialize (T : in out Test)
   is
   begin
      T.set_Name ("Search Tests");

      Framework.add_test_Routine (T, Matches_Test   'Access, "Matches Test");
      Framework.add_test_Routine (T, Characters_Test'Access, "Characters Test");
      Framework.add_test_Routine (T, Case_Test      'Access, "Case Test");
      Framework.add_test_Routine (T, Large_Test     'Access, "Large Test");
      Framework.add_test_Routine (T, Order_Test     'Access, "Order Test");
   end initialize;


end swig4ada_GUI_Tests.Search;
