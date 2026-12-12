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



   procedure check (Text     : in String;   Pattern     : in String;
                    Expected : in String;   match_Case  : in Boolean := True;
                                            whole_Words : in Boolean := False)
   is
      Found : constant String := Image (Matches_in (Text, Pattern, match_Case, whole_Words));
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



   procedure Words_Test
   is
      procedure check_Words (Text : in String;   Pattern : in String;   Expected : in String)
      is
      begin
         check (Text, Pattern, Expected, whole_Words => True);
      end check_Words;

   begin
      check_Words ("free xmlFree freeList free",   "free",   "0+4 22+4");     -- At the ends of the text.
      check       ("free xmlFree freeList free",   "free",   "0+4 22+4",   match_Case => False,   whole_Words => True);
      check       ("free xmlFree freeList free",   "free",   "0+4 8+4 13+4 22+4",   match_Case => False);
      check_Words ("Shape Shapes (Shape)",         "Shape",  "0+5 14+5");
      check_Words ("free_ _free free2 2free",      "free",   "");     -- '_' and a digit are of a word.
      check_Words ("free;free.free-free",          "free",   "0+4 5+4 10+4 15+4");
      check_Words ("free freex",                   "free",   "0+4");     -- The last character of the text is ahead of none.

      check_Words (e_Acute & "t" & e_Acute & " t " & e_Acute & "t",   "t",   "4+1");     -- A letter beyond ASCII is of a word,
      check_Words ("a" & e_Acute & " " & e_Acute,                    e_Acute,   "3+1");     -- and as the Pattern.

      check_Words ("free (p); xfree (q)",   "free (",   "0+6");     -- Only the Pattern's ends which are of a word are bounded,
      check_Words ("free (p); xfree (q)",   " (",       "4+2 15+2");
      check_Words ("(int) f(int",           "(int",     "0+4 7+4");
      check_Words ("aaa aa",                "aa",       "4+2");     -- One which is not whole leaves the next to be found.
      check_Words ("ab ab",                 "ab",       "0+2 3+2");
      check_Words ("abab ab",               "ab",       "5+2");     -- The second 'ab' of 'abab' is not whole either.
   end Words_Test;



   procedure Position_Test
   --
   -- Of what the user types to go to a line.
   --
   is
      procedure check_Position (Text : in String;   Line : in Natural;   Column : in Natural)
      is
         Found : constant Position := Position_of (Text);
      begin
         assert (Found = (Line, Column),   "'" & Text & "' is" & Found.Line'Image & Found.Column'Image & " ... failed !");
      end check_Position;

   begin
      check_Position ("120",            120,   0);
      check_Position ("120:5",          120,   5);
      check_Position ("  120 ",         120,   0);     -- Blanks around it,
      check_Position (" 12 : 5 ",        12,   5);     -- and around each.
      check_Position ("1",                1,   0);
      check_Position ("",                 0,   0);     -- Nothing,
      check_Position ("0",                0,   0);     -- no line,
      check_Position ("12:0",             0,   0);     -- no column,
      check_Position ("12:",              0,   0);
      check_Position (":5",               0,   0);
      check_Position ("-3",               0,   0);
      check_Position ("1x",               0,   0);
      check_Position ("1 2",              0,   0);
      check_Position ("1:2:3",            0,   0);
      check_Position ("9999999999",       0,   0);     -- or too many digits.
      check_Position ("999999999",  999_999_999,   0);
   end Position_Test;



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
         Exact  : constant String := Image (Matches_in (Big.all, "foo", match_Case => True,  whole_Words => False));
         Folded : constant String := Image (Matches_in (Big.all, "foo", match_Case => False, whole_Words => False));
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
      the_Matches : constant Match_Vector := Matches_in ("a.a.a", "a", match_Case => True, whole_Words => False);     -- At 0, 2 and 4.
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
      Framework.add_test_Routine (T, Words_Test     'Access, "Words Test");
      Framework.add_test_Routine (T, Large_Test     'Access, "Large Test");
      Framework.add_test_Routine (T, Position_Test  'Access, "Position Test");
      Framework.add_test_Routine (T, Order_Test     'Access, "Order Test");
   end initialize;


end swig4ada_GUI_Tests.Search;
