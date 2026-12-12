with
     ada.Characters.latin_1;


package body swig4ada_GUI.History
is
   use ada.Strings.unbounded;


   function Length (Self : in Edit) return Natural
   is
      Result : Natural := 0;
   begin
      for Each in 1 .. Length (Self.Text)
      loop
         if Character'Pos (Element (Self.Text, Each)) not in 16#80# .. 16#BF#     -- Not a further byte of a character.
         then
            Result := Result + 1;
         end if;
      end loop;

      return Result;
   end Length;



   function is_Further (Byte : in Character) return Boolean
   is (Character'Pos (Byte) in 16#80# .. 16#BF#);
   --
   -- Whether the Byte is a further one of a character of UTF-8, rather than its first.



   function Difference (old_Text : in String;   new_Text : in String) return Replacement
   is
      Shorter : constant Natural := Natural'Min (old_Text'Length, new_Text'Length);
      Head    :          Natural := 0;     -- How many bytes both begin with,
      Tail    :          Natural := 0;     -- and end with, after those.
      Count   :          Natural := 0;     -- Of the characters of the Head.


      function starts_Character (Text : in String;   Index : in Positive) return Boolean
      is (Index > Text'Last or else not is_Further (Text (Index)));

   begin
      while Head < Shorter
        and then old_Text (old_Text'First + Head) = new_Text (new_Text'First + Head)
      loop
         Head := Head + 1;
      end loop;

      while Head > 0                                                    -- Back to the start of a character, as two may differ only in their
        and then not starts_Character (old_Text, old_Text'First + Head)     -- further bytes. Both are UTF-8 and begin alike, so it is one in both.
      loop
         Head := Head - 1;
      end loop;

      while Tail < Shorter - Head
        and then old_Text (old_Text'Last - Tail) = new_Text (new_Text'Last - Tail)
      loop
         Tail := Tail + 1;
      end loop;

      while Tail > 0
        and then is_Further (old_Text (old_Text'Last - Tail + 1))     -- The same byte in both.
      loop
         Tail := Tail - 1;
      end loop;

      for Each in old_Text'First .. old_Text'First + Head - 1
      loop
         if not is_Further (old_Text (Each))
         then
            Count := Count + 1;
         end if;
      end loop;

      declare
         Deleted : constant Edit := (Kind   => Deletion,
                                     Offset => Count,
                                     Text   => to_unbounded_String (old_Text (old_Text'First + Head .. old_Text'Last - Tail)));
      begin
         return (Offset  => Count,
                 Deleted => Length (Deleted),
                 Text    => to_unbounded_String (new_Text (new_Text'First + Head .. new_Text'Last - Tail)));
      end;
   end Difference;



   --------------
   --- Attributes
   --

   function can_Undo (Self : in Item) return Boolean
   is
   begin
      return Self.Done > 0;
   end can_Undo;



   function can_Redo (Self : in Item) return Boolean
   is
   begin
      return Self.Done < Natural (Self.Edits.Length);
   end can_Redo;



   function is_Saved (Self : in Item) return Boolean
   is
   begin
      return Self.Saved = Self.Done;
   end is_Saved;



   --------------
   --- Operations
   --

   procedure clear (Self : in out Item)
   is
   begin
      Self.Edits.clear;

      Self.Done      := 0;
      Self.Saved     := 0;
      Self.in_Step   := False;
      Self.step_Size := 0;
   end clear;



   procedure mark_Saved (Self : in out Item)
   is
   begin
      Self.Saved := Self.Done;
   end mark_Saved;



   procedure begin_Step (Self : in out Item)
   is
   begin
      Self.in_Step   := True;
      Self.step_Size := 0;
   end begin_Step;



   procedure merge_Typing (Self : in out Item)
   --
   -- Makes one edit of the latest two, when both were typed and the latter carries on from
   -- the former.
   --
   is
      use ada.Characters.latin_1;

      function is_Blank (Self : in Character) return Boolean
      is (Self in ' ' | HT | LF | CR);

   begin
      if        Self.Done  < 2
        or else Self.Saved = Self.Done - 1     -- The user may wish to undo to the saved text.
      then
         return;
      end if;

      declare
         Prior  :          recorded_Edit := Self.Edits (Self.Done - 1);
         Latest : constant recorded_Edit := Self.Edits (Self.Done);
      begin
         if        not Prior .is_Typed
           or else not Latest.is_Typed
           or else Prior.is_Further
           or else Prior.Edit.Kind /= Latest.Edit.Kind
         then
            return;
         end if;

         case Latest.Edit.Kind
         is
            when Insertion =>
               declare
                  Last : constant Character := Element (Prior .Edit.Text, Length (Prior.Edit.Text));
                  Next : constant Character := Element (Latest.Edit.Text, 1);
               begin
                  if        Latest.Edit.Offset /= Prior.Edit.Offset + Length (Prior.Edit)
                    or else Next in LF | CR
                    or else (is_Blank (Last) and then not is_Blank (Next))     -- A new word.
                  then
                     return;
                  end if;

                  append (Prior.Edit.Text, Latest.Edit.Text);
               end;

            when Deletion =>
               if Latest.Edit.Offset = Prior.Edit.Offset                        -- By the delete key.
               then
                  append (Prior.Edit.Text, Latest.Edit.Text);

               elsif Latest.Edit.Offset + Length (Latest.Edit) = Prior.Edit.Offset     -- By backspace.
               then
                  Prior.Edit.Text   := Latest.Edit.Text & Prior.Edit.Text;
                  Prior.Edit.Offset := Latest.Edit.Offset;

               else
                  return;
               end if;
         end case;

         Self.Edits.replace_Element (Self.Done - 1, Prior);
         Self.Edits.delete_last;
         Self.Done := Self.Done - 1;
      end;
   end merge_Typing;



   procedure end_Step (Self : in out Item)
   is
   begin
      if Self.step_Size = 1
      then
         merge_Typing (Self);
      end if;

      Self.in_Step   := False;
      Self.step_Size := 0;
   end end_Step;



   procedure add (Self : in out Item;   new_Edit : in Edit)
   is
   begin
      Self.Edits.set_Length (ada.Containers.Count_type (Self.Done));     -- Forgets the edits which have been undone.

      if Self.Saved > Self.Done
      then
         Self.Saved := Unreachable;
      end if;

      Self.Edits.append (recorded_Edit' (Edit       => new_Edit,
                                         is_Typed   => Length (new_Edit) = 1,
                                         is_Further => Self.step_Size > 0));

      Self.Done      := Self.Done      + 1;
      Self.step_Size := Self.step_Size + 1;

      if not Self.in_Step
      then
         Self.end_Step;
      end if;
   end add;



   procedure undo (Self : in out Item;   apply : not null access procedure (the_Edit : in Edit))
   is
   begin
      while Self.can_Undo
      loop
         declare
            Latest : constant recorded_Edit := Self.Edits (Self.Done);
         begin
            Self.Done := Self.Done - 1;

            apply ((Kind   => (case Latest.Edit.Kind is when Insertion => Deletion,
                                                        when Deletion  => Insertion),
                    Offset => Latest.Edit.Offset,
                    Text   => Latest.Edit.Text));

            exit when not Latest.is_Further;
         end;
      end loop;
   end undo;



   procedure redo (Self : in out Item;   apply : not null access procedure (the_Edit : in Edit))
   is
   begin
      while Self.can_Redo
      loop
         Self.Done := Self.Done + 1;
         apply (Self.Edits (Self.Done).Edit);

         exit when         not Self.can_Redo
                   or else not Self.Edits (Self.Done + 1).is_Further;
      end loop;
   end redo;


end swig4ada_GUI.History;
