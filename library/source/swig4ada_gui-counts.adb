with
     ada.Characters.latin_1,
     ada.Strings.fixed,
     ada.Strings.unbounded;


package body swig4ada_GUI.Counts
is
   use
        ada.Characters.latin_1;



   procedure add (Name : in String;   To : in out Maps.Map)
   is
      Cursor : constant Maps.Cursor := To.find (Name);
   begin
      if Maps.has_Element (Cursor)
      then   To.replace_Element (Cursor, Maps.Element (Cursor) + 1);
      else   To.insert          (Name, 1);
      end if;
   end add;



   function Total (of_Counts : in Maps.Map) return Natural
   is
      Result : Natural := 0;
   begin
      for Each of of_Counts
      loop
         Result := Result + Each;
      end loop;

      return Result;
   end Total;



   function Image (of_Counts : in Maps.Map) return String
   is
      use ada.Strings.unbounded;

      Result : unbounded_String;
   begin
      for Each in of_Counts.iterate
      loop
         append (Result, ada.Strings.fixed.Trim (Maps.Element (Each)'Image, ada.Strings.Left) & HT & Maps.Key (Each) & LF);
      end loop;

      return to_String (Result);
   end Image;



   function Value (Image : in String) return Maps.Map
   is
      use ada.Strings.fixed;

      Result : Maps.Map;
      First  : Positive := Image'First;
      Last   : Natural;
      Tab    : Natural;
   begin
      while First <= Image'Last
      loop
         Last := Index (Image, [1 => LF], From => First);
         Last := (if Last = 0 then Image'Last else Last - 1);     -- The last line may have no line end.
         Tab  := Index (Image (First .. Last), [1 => HT]);

         if Tab /= 0
         then
            declare
               Count : Positive;
            begin
               Count := Positive'Value (Image (First .. Tab - 1));
               Result.include (Image (Tab + 1 .. Last), Count);

            exception
               when Constraint_Error =>     -- Not a count.
                  null;
            end;
         end if;

         First := Last + 2;
      end loop;

      return Result;
   end Value;


end swig4ada_GUI.Counts;
