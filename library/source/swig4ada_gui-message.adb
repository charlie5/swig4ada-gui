with
     GNAT.Regpat,
     ada.Characters.latin_1;


package body swig4ada_GUI.Message
is
   place_Pattern : constant GNAT.Regpat.Pattern_Matcher := GNAT.Regpat.compile ("^((.+?):([0-9]{1,9}|EOF)(:[0-9]{1,9})?): ");     -- The column is that of a compiler.


   function Place_of (Text : in String) return Place
   is
      use
           GNAT.Regpat,
           ada.Strings.unbounded;

      Found : Match_array (0 .. 3);
   begin
      match (place_Pattern, Text, Found);

      if Found (0) = no_Match
      then
         return (others => <>);
      end if;

      declare
         Line : constant String := Text (Found (3).First .. Found (3).Last);
      begin
         return (Filename => to_unbounded_String (Text (Found (2).First .. Found (2).Last)),
                 Line     => (if Line = "EOF" then 0 else Natural'Value (Line)),
                 Length   => Found (1).Last - Found (1).First + 1);
      end;
   end Place_of;



   function is_Progress (Text : in String) return Boolean
   is
      function begins_with (Prefix : in String) return Boolean
      is (        Text'Length >= Prefix'Length
          and then Text (Text'First .. Text'First + Prefix'Length - 1) = Prefix);

   begin
      return    (for all Each of Text => Each in ' ' | ada.Characters.latin_1.HT | ada.Characters.latin_1.CR)
        or else Text in "Parsing C headers."
                      | "Pruning out unknown C types."
                      | "Pruning out C variables."
                      | "Pruning out C functions."
                      | "Transforming the main module."
                      | "Creating source for the main module."
                      | "Ada binding generated."
        or else begins_with ("Processing module: '")
        or else begins_with ("Binding function: '")
        or else begins_with ("Creating package '");
   end is_Progress;


end swig4ada_GUI.Message;
