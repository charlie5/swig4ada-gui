with
     swig4ada_GUI.History,

     ada.Characters.latin_1,
     ada.Containers.Vectors,
     ada.Numerics.discrete_Random,
     ada.Strings.unbounded;


package body swig4ada_GUI_Tests.History
is
   use
        Ahven,
        swig4ada_GUI.History,

        ada.Characters.latin_1,
        ada.Strings.unbounded;


   ------------
   --- The Text
   --
   -- A plain model of the text being edited, with which the history is compared.
   --

   package character_Vectors is new ada.Containers.Vectors (Positive, unbounded_String);     -- Each element is one character, as UTF-8.
   subtype character_Vector  is     character_Vectors.Vector;

   use type character_Vector;


   the_Text    : character_Vector;
   the_History : Item;


   function Length return Natural
   is (Natural (the_Text.Length));


   function Image return String
   is
      Result : unbounded_String;
   begin
      for Each of the_Text
      loop
         append (Result, Each);
      end loop;

      return to_String (Result);
   end Image;



   function to_Characters (Text : in String) return character_Vector
   is
      Result : character_Vector;
   begin
      for Each of Text
      loop
         if Character'Pos (Each) in 16#80# .. 16#BF#     -- A further byte of the character.
         then   append (Result (Result.last_Index), Each);
         else   Result.append (to_unbounded_String ([1 => Each]));
         end if;
      end loop;

      return Result;
   end to_Characters;



   procedure apply (the_Edit : in Edit)
   is
      Characters : constant character_Vector := to_Characters (to_String (the_Edit.Text));
   begin
      assert (swig4ada_GUI.History.Length (the_Edit) = Natural (Characters.Length),   "Length ... failed !");

      case the_Edit.Kind
      is
         when Insertion =>
            assert (the_Edit.Offset <= Length,   "an insertion is beyond the text ... failed !");
            the_Text.insert_Vector (Before   => the_Edit.Offset + 1,
                                    new_Item => Characters);

         when Deletion =>
            for Each of Characters
            loop
               assert (the_Text (the_Edit.Offset + 1) = Each,   "a deletion is of other text ... failed !");
               the_Text.delete  (the_Edit.Offset + 1);
            end loop;
      end case;
   end apply;


   procedure undo is begin   the_History.undo (apply'Access);   end undo;
   procedure redo is begin   the_History.redo (apply'Access);   end redo;



   --------------
   --- User Edits
   --

   procedure insert (Text : in String;   Offset : in Natural)
   is
      the_Edit : constant Edit := (Insertion, Offset, to_unbounded_String (Text));
   begin
      the_History.add (the_Edit);
      apply (the_Edit);
   end insert;



   procedure delete (Count : in Natural;   Offset : in Natural)
   is
      Text : unbounded_String;
   begin
      for Each in Offset + 1 .. Offset + Count
      loop
         append (Text, the_Text (Each));
      end loop;

      the_History.add ((Deletion, Offset, Text));
      apply           ((Deletion, Offset, Text));
   end delete;



   procedure type_in (Text : in String)
   --
   -- At the end of the text, a character at a time.
   --
   is
   begin
      for Each of to_Characters (Text)
      loop
         insert (to_String (Each), Offset => Length);
      end loop;
   end type_in;



   procedure begin_with (Text : in String)
   is
   begin
      the_Text := to_Characters (Text);
      the_History.clear;
   end begin_with;



   procedure check (Expected : in String)
   is
   begin
      assert (Image = Expected,   "the text is '" & Image & "', not '" & Expected & "' ... failed !");
   end check;



   ---------
   --- Tests
   --

   procedure typed_words_Test
   is
   begin
      begin_with ("");
      type_in ("int  add" & LF & "café");

      undo;   check ("int  add" & LF);
      undo;   check ("int  add");
      undo;   check ("int  ");
      undo;   check ("");
      undo;   check ("");
      assert (not the_History.can_Undo,   "nothing should be left to undo ... failed !");

      redo;   check ("int  ");
      redo;   check ("int  add");
      redo;   check ("int  add" & LF);
      redo;   check ("int  add" & LF & "café");
      redo;   check ("int  add" & LF & "café");
      assert (not the_History.can_Redo,   "nothing should be left to redo ... failed !");
   end typed_words_Test;



   procedure apart_Test
   --
   -- Characters typed at different places are not one step.
   --
   is
   begin
      begin_with ("abc");
      insert ("x", Offset => 0);
      insert ("y", Offset => 4);   check ("xabcy");

      undo;   check ("xabc");
      undo;   check ("abc");
   end apart_Test;



   procedure rubbed_out_Test
   is
   begin
      begin_with ("abcdef");

      for Each in reverse 3 .. 5     -- By backspace.
      loop
         delete (1, Offset => Each);
      end loop;

      check ("abc");
      undo;   check ("abcdef");
      redo;   check ("abc");

      begin_with ("abcdef");

      for Each in 1 .. 3             -- By the delete key.
      loop
         delete (1, Offset => 1);
      end loop;

      check ("aef");
      undo;   check ("abcdef");
      redo;   check ("aef");
   end rubbed_out_Test;



   procedure step_Test
   --
   -- The replacing of a selection, as by a paste, is one step.
   --
   is
   begin
      begin_with ("abcd");

      the_History.begin_Step;
      delete (2,     Offset => 1);
      insert ("€uro", Offset => 1);
      the_History.end_Step;

      type_in ("x");
      check ("a€urodx");

      undo;   check ("a€urod");
      undo;   check ("abcd");
      redo;   check ("a€urod");
   end step_Test;



   procedure saved_Test
   is
      procedure check_Saved (Expected : in Boolean)
      is
      begin
         assert (the_History.is_Saved = Expected,   "'" & Image & "' is " & (if Expected then "not " else "") & "saved ... failed !");
      end check_Saved;

   begin
      begin_with ("");      check_Saved (True);
      type_in    ("abc");   check_Saved (False);

      the_History.mark_Saved;
      type_in ("def");      check_Saved (False);

      undo;   check ("abc");      check_Saved (True);      -- Though the word was typed as one.
      undo;   check ("");         check_Saved (False);
      redo;   check ("abc");      check_Saved (True);
      undo;

      type_in ("xyz");            check_Saved (False);     -- The saved text can no longer be reached.
      undo;   check ("");         check_Saved (False);
   end saved_Test;



   procedure Difference_Test
   --
   -- The span which two texts differ by, of whole characters, which made into the new text
   -- leaves the old one as the new.
   --
   is
      e_Acute       : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);     -- 'é',
      e_Grave       : constant String := Character'Val (16#C3#) & Character'Val (16#A8#);     -- 'è', which begins as it does,
      i_Tilde       : constant String := Character'Val (16#C4#) & Character'Val (16#A9#);     -- and 'ĩ', which ends as it does.


      procedure check (old_Text : in String;   new_Text : in String;
                       Offset   : in Natural;  Deleted  : in Natural;   Text : in String)
      is
         Found : constant Replacement := Difference (old_Text, new_Text);
         Image : constant String      := Found.Offset'Image & Found.Deleted'Image & " '" & to_String (Found.Text) & "'";
      begin
         assert (Found.Offset = Offset and Found.Deleted = Deleted and Found.Text = Text,
                 "of '" & old_Text & "' and '" & new_Text & "', it is" & Image & " ... failed !");
      end check;

   begin
      check ("%ignore foo;",   "%ignore bar;",   Offset => 8,   Deleted => 3,   Text => "bar");
      check ("abc",            "abc",            Offset => 3,   Deleted => 0,   Text => "");        -- None.
      check ("abc",            "abXc",           Offset => 2,   Deleted => 0,   Text => "X");       -- Inserted,
      check ("abXc",           "abc",            Offset => 2,   Deleted => 1,   Text => "");        -- or deleted.
      check ("aa",             "aaa",            Offset => 2,   Deleted => 0,   Text => "a");       -- The end is not taken for the beginning too.
      check ("",               "abc",            Offset => 0,   Deleted => 0,   Text => "abc");
      check ("abc",            "",               Offset => 0,   Deleted => 3,   Text => "");

      check (e_Acute,          e_Grave,          Offset => 0,   Deleted => 1,   Text => e_Grave);          -- Not half of a character.
      check ("x" & e_Acute,    "x" & e_Grave,    Offset => 1,   Deleted => 1,   Text => e_Grave);
      check (e_Acute,          i_Tilde,          Offset => 0,   Deleted => 1,   Text => i_Tilde);          -- Nor at the end.
      check (e_Acute & "a",    e_Acute & "b",    Offset => 1,   Deleted => 1,   Text => "b");              -- The offset is of characters,
      check ("a" & e_Acute,    "b" & e_Acute,    Offset => 0,   Deleted => 1,   Text => "b");
      check (e_Acute & e_Acute & "x" & e_Acute,   e_Acute & e_Acute & e_Acute,
                                                 Offset => 2,   Deleted => 1,   Text => "");               -- and so is what is deleted.
   end Difference_Test;



   procedure random_Test
   --
   -- Makes many random edits, with undoing, redoing and saving among them.
   --
   is
      package random_Naturals is new ada.Numerics.discrete_Random (Natural);

      the_Generator : random_Naturals.Generator;


      function Random (Below : in Positive) return Natural
      is (random_Naturals.Random (the_Generator) mod Below);


      function random_Text (Count : in Positive) return String
      is
         Result : unbounded_String;
      begin
         for Each in 1 .. Count
         loop
            case Random (8)
            is
               when 0      =>   append (Result, ' ');
               when 1      =>   append (Result, LF);
               when 2      =>   append (Result, CR);
               when 3      =>   append (Result, "é");
               when 4      =>   append (Result, "€");
               when 5      =>   append (Result, "😀");
               when others =>   append (Result, 'a');
            end case;
         end loop;

         return to_String (Result);
      end random_Text;


      procedure edit_at_Random
      is
      begin
         if Length > 0 and then Random (2) = 0
         then
            declare
               Offset : constant Natural := Random (Length);
            begin
               delete (1 + Random (Natural'Min (3, Length - Offset)), Offset);
            end;
         else
            insert (random_Text (Count => 1 + Random (4)), Offset => Random (Length + 1));
         end if;
      end edit_at_Random;


      saved_Text : character_Vector;


      procedure check_Saved
      is
      begin
         if the_History.is_Saved
         then
            assert (the_Text = saved_Text,   "the text is not as it was saved ... failed !");
         end if;
      end check_Saved;


      Cursor                          : Natural;
      first_Text, last_Text, Any_Text : character_Vector;

   begin
      for Seed in 1 .. 300
      loop
         random_Naturals.reset (the_Generator, Seed);     -- So that a failure can be repeated.

         begin_with ("Some café" & LF);
         first_Text := the_Text;
         saved_Text := the_Text;
         Cursor     := 0;

         for Each in 1 .. 200
         loop
            Cursor := Natural'Min (Cursor, Length);

            case Random (12)
            is
               when 0 .. 3 =>     -- Type a character.
                  insert (random_Text (Count => 1), Offset => Cursor);
                  Cursor := Cursor + 1;

               when 4 =>          -- Press backspace.
                  if Cursor > 0
                  then
                     Cursor := Cursor - 1;
                     delete (1, Offset => Cursor);
                  end if;

               when 5 =>          -- Press the delete key.
                  if Cursor < Length
                  then
                     delete (1, Offset => Cursor);
                  end if;

               when 6 =>
                  Cursor := Random (Length + 1);

               when 7 =>
                  edit_at_Random;

               when 8 =>
                  the_History.begin_Step;

                  for Count in 1 .. Random (4)
                  loop
                     edit_at_Random;
                  end loop;

                  the_History.end_Step;

               when 9 =>
                  if the_History.can_Undo
                  then
                     Any_Text := the_Text;
                     undo;
                     redo;
                     assert (the_Text = Any_Text,   "undo, then redo ... failed !");
                     undo;
                  end if;

               when 10 =>
                  if the_History.can_Redo
                  then
                     Any_Text := the_Text;
                     redo;
                     undo;
                     assert (the_Text = Any_Text,   "redo, then undo ... failed !");
                     redo;
                  end if;

               when others =>
                  the_History.mark_Saved;
                  saved_Text := the_Text;
            end case;

            check_Saved;
         end loop;

         while the_History.can_Redo loop   redo;   check_Saved;   end loop;
         last_Text := the_Text;

         while the_History.can_Undo loop   undo;   check_Saved;   end loop;
         assert (the_Text = first_Text,   "to undo all, of seed" & Seed'Image & " ... failed !");

         while the_History.can_Redo loop   redo;   check_Saved;   end loop;
         assert (the_Text = last_Text,    "to redo all, of seed" & Seed'Image & " ... failed !");
      end loop;
   end random_Test;



   overriding
   procedure initialize (T : in out Test)
   is
   begin
      T.set_Name ("History Tests");

      Framework.add_test_Routine (T, typed_words_Test'Access, "typed words Test");
      Framework.add_test_Routine (T, apart_Test      'Access, "apart Test");
      Framework.add_test_Routine (T, rubbed_out_Test 'Access, "rubbed out Test");
      Framework.add_test_Routine (T, step_Test       'Access, "step Test");
      Framework.add_test_Routine (T, saved_Test      'Access, "saved Test");
      Framework.add_test_Routine (T, random_Test     'Access, "random Test");
      Framework.add_test_Routine (T, Difference_Test 'Access, "Difference Test");
   end initialize;


end swig4ada_GUI_Tests.History;
