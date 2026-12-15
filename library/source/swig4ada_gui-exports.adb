with
     swig4ada_GUI.text_File,

     ada.Characters.latin_1,
     ada.Directories,
     ada.Streams.Stream_IO,
     ada.Unchecked_Deallocation,
     Interfaces;


package body swig4ada_GUI.Exports
is
   use ada.Streams,
       Interfaces;

   type Bytes is access Stream_Element_Array;
   type Text  is access String;

   procedure free is new ada.Unchecked_Deallocation (Stream_Element_Array, Bytes);
   procedure free is new ada.Unchecked_Deallocation (String,               Text);

   bad_File : exception;

   -- Those of a library which is read, at most, as to read the 539,000 of TensorFlow's
   -- libtensorflow_framework.so takes 0.5 s in the debug mode, and LLVM's 47,600 0.04 s.
   --
   most_Symbols : constant := 100_000;



   function Value (Data   : in Stream_Element_Array;
                   First  : in Stream_Element_Offset;
                   Length : in Stream_Element_Offset) return Unsigned_64
   --
   -- That of the Length bytes from the First, the least first, as of x86_64.
   --
   is
      Result : Unsigned_64 := 0;
   begin
      for Each in reverse First .. First + Length - 1
      loop
         Result := Shift_Left (Result, 8) or Unsigned_64 (Data (Each));
      end loop;

      return Result;
   end Value;



   procedure check (File : in ada.Streams.Stream_IO.File_Type;   Offset, Size : in Unsigned_64)
   --
   -- That the File has the Size bytes from the Offset, as one which is not whole may not, and
   -- goes to the Offset.
   --
   is
      use ada.Streams.Stream_IO;
   begin
      if        Size = 0
        or else Offset + Size > Unsigned_64 (ada.Streams.Stream_IO.Size (File))
      then
         raise bad_File;
      end if;

      set_Index (File, Positive_Count (Offset + 1));
   end check;



   function read (File : in ada.Streams.Stream_IO.File_Type;   Offset, Size : in Unsigned_64) return Bytes
   --
   -- The Size bytes of the File from the Offset, which the caller frees.
   --
   is
      use ada.Streams.Stream_IO;

      Result : Bytes;
      Last   : Stream_Element_Offset;
   begin
      check (File, Offset, Size);
      Result := new Stream_Element_Array (0 .. Stream_Element_Offset (Size) - 1);
      read (File, Result.all, Last);

      if Last /= Result'Last
      then
         free (Result);
         raise bad_File;
      end if;

      return Result;
   end read;



   function read (File : in ada.Streams.Stream_IO.File_Type;   Offset, Size : in Unsigned_64) return Text
   --
   -- As text, from 1, so that a C string is at its offset after that.
   --
   is
      use ada.Streams.Stream_IO;

      Result : Text;
   begin
      check (File, Offset, Size);
      Result := new String (1 .. Natural (Size));
      String'Read (Stream (File), Result.all);     -- At once, as GNAT reads a String.
      return Result;

   exception
      when others =>
         free (Result);
         raise bad_File;
   end read;



   function plain_Name (Text : in String;   First : in Positive) return String
   --
   -- That of the symbol of the Text which begins at the First, and ends at the end of the Text
   -- or at a nul, as each of a table of the names of symbols does. Only the plain part of one
   -- of C++ is read, as the rest of it is most of it.
   --
   is
      function has_Ended (Each : in Positive) return Boolean
      is (Each > Text'Last or else Text (Each) = ada.Characters.latin_1.NUL);


      procedure next_Part (Each   : in out Positive;
                           Length :    out Natural;
                           is_Bad : in out Boolean)
      --
      -- The Length of the name of the part of the symbol which Each is at, after which Each is
      -- at its first character, else 0, as where the 'S' of a substitution, the 'I' of the
      -- arguments of a template or the 'C' of a constructor ends what is plain; is_Bad where the
      -- name would go on past the symbol.
      --
      is
      begin
         Length := 0;

         if        has_Ended (Each)
           or else Text (Each) not in '1' .. '9'
         then
            return;
         end if;

         while     not has_Ended (Each)
           and then Text (Each) in '0' .. '9'
         loop
            if Length > Text'Length
            then
               is_Bad := True;
               return;
            end if;

            Length := Length * 10 + Character'Pos (Text (Each)) - Character'Pos ('0');
            Each   := Each + 1;
         end loop;

         if        Length > Text'Last - Each + 1
           or else (for some Part in Each .. Each + Length - 1 => Text (Part) = ada.Characters.latin_1.NUL)
         then
            is_Bad := True;
            Length := 0;
         end if;
      end next_Part;


      Each      : Positive := First + 2;
      Start     : Positive;
      is_Nested : Boolean;
      is_Bad    : Boolean  := False;
      Length    : Natural;
      Total     : Natural  := 0;

   begin
      if        has_Ended (First)
        or else has_Ended (First + 1)
        or else has_Ended (First + 2)
        or else Text (First .. First + 1) /= "_Z"
      then
         Each := First;     -- Of C.

         while not has_Ended (Each)
         loop
            Each := Each + 1;
         end loop;

         return Text (First .. Each - 1);
      end if;

      is_Nested := Text (Each) = 'N';

      if is_Nested
      then
         Each := Each + 1;

         while     not has_Ended (Each)
           and then Text (Each) in 'r' | 'V' | 'K' | 'R' | 'O'     -- The qualifiers of a member function.
         loop
            Each := Each + 1;
         end loop;
      end if;

      Start := Each;

      loop     -- How long the name is, so that no more than that is made, as it is for each of 370,000 symbols.
         next_Part (Each, Length, is_Bad);
         exit when Length = 0;

         Total := Total + (if Total = 0 then 0 else 2) + Length;
         Each  := Each + Length;

         exit when not is_Nested;
      end loop;

      if is_Bad
      then
         return "";
      end if;

      declare
         Result : String (1 .. Total);     -- Each part, after a '::' but the first.
         Last   : Natural := 0;
      begin
         Each := Start;

         loop
            next_Part (Each, Length, is_Bad);
            exit when Length = 0;

            if Last > 0
            then
               Result (Last + 1 .. Last + 2) := "::";
               Last := Last + 2;
            end if;

            Result (Last + 1 .. Last + Length) := Text (Each .. Each + Length - 1);
            Last := Last + Length;
            Each := Each + Length;

            exit when not is_Nested;
         end loop;

         return Result;
      end;
   end plain_Name;



   function plain_Name (Symbol : in String) return String
   is (if Symbol = "" then "" else plain_Name (Symbol, First => Symbol'First));



   procedure add_Exports (Library : in     String;
                          Names   : in     Header.Name_Set;
                          Found   : in out Header.Name_Set;
                          Depth   : in     Natural;
                          Every   : in     Boolean := False)
   --
   -- Adds to the Found those of the Names, or Every name, which the Library exports, and which
   -- those which it names do, where it is a script of the linker, but not those of a script
   -- which they name, as a loop of them would never end.
   --
   is
      use ada.Streams.Stream_IO;

      File    : File_Type;
      Head    : Stream_Element_Array (0 .. 63);
      Last    : Stream_Element_Offset;
      Table   : Bytes;
      Symbols : Bytes;
      Strings : Text;     -- The names of the Symbols, each up to a nul.


      procedure clean
      is
      begin
         free (Table);
         free (Symbols);
         free (Strings);

         if is_Open (File)
         then
            close (File);
         end if;
      end clean;


      procedure add_Named
      --
      -- Those of each library which the script names in full, as 'GROUP ( /usr/lib/libm.so.6 ...)'.
      --
      is
         use type ada.Directories.File_Size;

         Text  : constant String := (if ada.Directories.Size (Library) < 65_536 then text_File.load (Library)
                                                                                  else "");
         First : Natural := 0;
      begin
         for Each in Text'Range
         loop
            if Text (Each) in ' ' | ada.Characters.latin_1.HT | ada.Characters.latin_1.LF | ada.Characters.latin_1.CR | '(' | ')' | ','
            then
               if         First /= 0
                 and then Text (First) = '/'
               then
                  add_Exports (Text (First .. Each - 1), Names, Found, Depth + 1, Every);
               end if;

               First := 0;

            elsif First = 0
            then
               First := Each;
            end if;
         end loop;
      end add_Named;


   begin
      open (File, in_File, Library);
      read (File, Head, Last);

      if        Last /= Head'Last
        or else Head (0 .. 3) /= [16#7F#, Character'Pos ('E'), Character'Pos ('L'), Character'Pos ('F')]
      then
         close (File);

         if Depth = 0
         then
            add_Named;
         end if;

         return;
      end if;

      if        Head (4) /= 2     -- Of 64 bits,
        or else Head (5) /= 1     -- the least byte first.
      then
         close (File);
         return;
      end if;

      declare
         Sections_At : constant Unsigned_64 := Value (Head, 16#28#, 8);
         Entry_Size  : constant Unsigned_64 := Value (Head, 16#3A#, 2);
         Sections    : constant Unsigned_64 := Value (Head, 16#3C#, 2);
      begin
         Table := read (File, Sections_At, Entry_Size * Sections);

         for Each in 0 .. Sections - 1
         loop
            declare
               First : constant Stream_Element_Offset := Stream_Element_Offset (Each * Entry_Size);
            begin
               if Value (Table.all, First + 4, 4) = 11     -- The dynamic symbols (SHT_DYNSYM),
               then
                  if Value (Table.all, First + 32, 8) / 24 > most_Symbols
                  then
                     exit;
                  end if;

                  declare
                     Link : constant Stream_Element_Offset := Stream_Element_Offset (Value (Table.all, First + 40, 4) * Entry_Size);     -- and their names.
                  begin
                     Symbols := read (File, Value (Table.all, First + 24, 8), Value (Table.all, First + 32, 8));
                     Strings := read (File, Value (Table.all, Link  + 24, 8), Value (Table.all, Link  + 32, 8));
                  end;

                  exit;
               end if;
            end;
         end loop;
      end;

      if Symbols /= null
      then
         for Each in 0 .. Stream_Element_Offset (Symbols'Length) / 24 - 1
         loop
            declare
               First : constant Stream_Element_Offset := Each * 24;
               Kind  : constant Stream_Element        := Symbols (First + 4) mod 16;     -- Of its information.
            begin
               if         Value (Symbols.all, First + 6, 2) /= 0     -- It is defined here,
                 and then Kind in 1 | 2 | 10                         -- of a variable or a function, or one chosen as it is loaded.
               then
                  declare
                     Name : constant String := plain_Name (Strings.all, First => Natural (Value (Symbols.all, First, 4)) + 1);
                  begin
                     if         Name /= ""
                       and then (Every or else Names.contains (Name))
                     then
                        Found.include (Name);
                     end if;
                  end;
               end if;
            end;
         end loop;
      end if;

      clean;

   exception
      when others =>
         clean;     -- As a file which can not be read exports nothing more.
   end add_Exports;



   function Exported (Names : in Header.Name_Set;   Library : in String) return Header.Name_Set
   is
   begin
      return Found : Header.Name_Set
      do
         add_Exports (Library, Names, Found, Depth => 0);
      end return;
   end Exported;



   function Names_of (Library : in String) return Header.Name_Set
   is
   begin
      return Found : Header.Name_Set
      do
         add_Exports (Library, Header.Name_Sets.empty_Set, Found, Depth => 0, Every => True);
      end return;
   end Names_of;


end swig4ada_GUI.Exports;
