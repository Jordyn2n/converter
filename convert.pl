use strict;
use warnings;
use Data::Dumper;

sub parse_csv_line {
    my ($input_string) = @_;
    my @fields;
    my $values = '';
    my $inside_quotes = 0;
    for (my $i = 0; $i < length($input_string); $i++) {
        my $char = substr($input_string, $i, 1);
        if ($char eq '"') {
            if (!$inside_quotes) {
                $inside_quotes = 1;
            } else {
                $inside_quotes = 0;
                push @fields, $values;
                $values = '';
            }
        }
        elsif ($char eq ',' && !$inside_quotes) {
            if ($values ne '') {
                push @fields, $values;
                $values = '';
            }
        }
        else {
            $values .= $char;
        }
    }
    if ($values ne '') {
    push @fields, $values;
    }
    return @fields;
}

sub read_file_content {
    my ($file_path, $mode) = @_;
    my $file_handle;
    if ( !open($file_handle, $mode, $file_path) ) {
        print "Kann Datei nicht öffnen: $file_path\n";
        exit 1;
    }
    # Slurp-Modus aktivieren
    local $/ = undef;
    # Dateiinhalt vollständig lesen 
    my $content = <$file_handle>;
    close $file_handle;
    return $content;
}

sub write_file_content {
    my ($file_path, $mode, $content) = @_;
    my $file_handle;
    if (!open($file_handle, $mode, $file_path)) {
        print "Kann Datei nicht schreiben: $file_path\n";
        exit 1;
    }
    # Inhalt in Datei schreiben
    print $file_handle $content;
    close $file_handle;
}

# CSV JSON zu Hash Array konvertieren
sub parse_csv {
    my ($csv_file_path) = @_;
    my $csv_string = read_file_content($csv_file_path, '<:encoding(UTF-8)');
    my @csv_lines = split /\r\n|\r|\n/, $csv_string;
    my $header = $csv_lines[0];
    my @header_fields = parse_csv_line($header);
    #entferne Header
    shift @csv_lines;
    my @list;
    foreach my $row (@csv_lines) {
        my %entries;
        my @values = parse_csv_line($row);
        @entries{@header_fields} = @values;
        push @list, \%entries;
    }
    return \@list;
}

# CSV JSON zu Hash Array konvertieren
sub parse_xml {
    my ($xml_file_path) = @_;
    my $xml_string = read_file_content($xml_file_path, '<:encoding(UTF-8)');
    my @allrows = split /<\/row>/, $xml_string;
    my @list;
    foreach my $row (@allrows) {
        my @header = split /<row>/, $row;
        #transform in lines
        #get keys and values
        if(!defined $header[1]){
        next;
        }
        my @lines = split /\r\n|\n|\r/, $header[1];
        my %hash;
        shift @lines;
        foreach my $line (@lines){
            my $kv = $line;
            $kv =~ s/<//g;
            my @keyvalues = split />/, $kv;
            my $key = $keyvalues[0];
            #trim value
            $key =~ s/^\s+|\s+$//g;
            if($key eq "") {
                next;
            }
            my @values = split /\//, $keyvalues[1];
            my $value = $values[0];
            $hash{$key} = $value;
        }
        if(%hash) {
            push @list, \%hash;
        }
    }
    return \@list;
}

# JSON zu Hash Array konvertieren
sub parse_json {
my ($json_file_path) = @_;
my $json_string = read_file_content($json_file_path, '<:encoding(UTF-8)');
my @list;
my $first_char = substr($json_string, 0, 1);
if($first_char eq '[') {
    $json_string = substr($json_string, 1);
}
my $last_char = substr($json_string, -1);
if($last_char eq ']') {
    $json_string = substr($json_string, 1);
}
# entferne last }
for(my $i=length($json_string)-1; $i>=0; --$i){
    my $char = substr($json_string, $i, 1);
    chop($json_string);
    if($char eq '}'){
        last;
    }
}
# split json in hash list
my @list_of_hash_string = split /},/, $json_string;
foreach my $hash_string (@list_of_hash_string){
    # transform hash in keys and values
    my @keyvalues = split/,/, $hash_string;
    my %hash;
    # transform one key and value
    foreach my $keyvalue (@keyvalues){
        my @kv = split /:/, $keyvalue;
        # copy key
        my $key = '';
        my $inside_quotes = 0;
        for (my $i = 0; $i < length($kv[0]); $i++) {
            my $char = substr($kv[0], $i, 1);
            if ($char eq '"') {
                if (!$inside_quotes) {
                    $inside_quotes = 1;
                } else {
                    $inside_quotes = 0;
                }
            } elsif ($char ne '"' && $inside_quotes) {
                $key .= $char;
            }
        }       
        # print und trim $values
        my $value = $kv[1];
        if ($value =~ /"/) {
            # delete "
            $value =~ s/"//g;
            # trim string
            $value =~ s/^\s+|\s+$//g;
        } else {
            $value =~ s/^\s+|\s+$//g;
        }
        # change bool values
        my %bool_perl = ('true' => 1, 'false' => 0, 'null' => undef);
        if($value =~ /true|false|null/){
            $value = $bool_perl{$value};
        }
        $hash{$key} = $value;
    }
    push @list, \%hash;
    }
    return \@list;
}

sub write_json {
    my ($list, $json_file_path) = @_;
    my $json_string = "[\n";
    foreach my $element (@$list){
    my @keys = sort keys %{$element};
    my $spaces = "   ";
    my $spaces_between = "      ";
    $json_string .= $spaces."{\n";
    for my $key (@keys) {
        $json_string .= $spaces_between."\"$key\" : ";
        my $value = $element->{$key};
        if($value =~ /^-?\d+(?:\.\d+)?$/ || $value =~ /true|false|null/){
        $json_string .= "$value,\n";
        } else {
        $json_string .= "\"$value\",\n";
        }
    }
    chop($json_string);
    chop($json_string);
    $json_string .= "\n";
    $json_string .= $spaces."},\n";
    }
    chop($json_string);
    chop($json_string);
    $json_string .= "\n]\n";
    write_file_content($json_file_path, '>:encoding(UTF-8)', $json_string);
}

sub write_csv {
    my ($list, $csv_file_path) = @_;
    my $csv_string;
    my @header = sort keys %{@$list[0]};
    $csv_string = join(',', @header);
    $csv_string .= "\n";
    foreach my $element (@$list){
        my @keys = sort keys %{$element};
        foreach my $key (@keys){
            $csv_string .= $element->{$key}.",";
        }
        chop($csv_string);
        $csv_string .= "\n";
    }
    write_file_content($csv_file_path, '>:encoding(UTF-8)', $csv_string);
}

sub write_xml {
    my ($list, $xml_file_path) = @_;
    my $xml_string;
    $xml_string = "<?xml version=\"1.0\" encoding=\"UTF-8\" ?>\n<table>\n";
    my $space_row = "  ";
    my $space_kv = "    ";
    foreach my $element (@$list) {
        $xml_string .= $space_row."<row>\n";
        my @keys = sort keys %{$element};
        foreach my $key (@keys) {
            my $value = $element->{$key};
            $xml_string .= $space_kv."<$key>$value</$key>\n";
        }
        $xml_string .= $space_row."</row>\n";
    }
    $xml_string .= "</table>\n";
    write_file_content($xml_file_path, '>:encoding(UTF-8)', $xml_string);
}

# main programm
if (@ARGV == 2) {
    my ($infile, $outfile) = @ARGV;
    # Erweiterungen extrahieren
    my @extention_if_split = split/\./, $infile;
    my @extention_of_split = split/\./, $outfile;
    my $ext_infile = $extention_if_split[1];
    my $ext_outfile = $extention_of_split[1];
    if ($ext_infile && $ext_outfile) {
        if ($ext_infile eq "csv" && $ext_outfile eq "json") {
            my $csv_data= parse_csv($infile);
            write_json($csv_data, $outfile);
        } elsif ($ext_infile eq "csv" && $ext_outfile eq "xml") {
            my $csv_data= parse_csv($infile);
            write_xml($csv_data, $outfile);
        } elsif ($ext_infile eq "json" && $ext_outfile eq "csv") {
            my $json_data= parse_json($infile);
            write_csv($json_data, $outfile);
        } elsif ($ext_infile eq "json" && $ext_outfile eq "xml") {
            my $json_data= parse_json($infile);
            write_xml($json_data, $outfile);
        } elsif ($ext_infile eq "xml" && $ext_outfile eq "csv") {
            my $xml_data= parse_xml($infile); 
            write_csv($xml_data, $outfile);
        } elsif ($ext_infile eq "xml" && $ext_outfile eq "json") {
            my $xml_data= parse_xml($infile); 
            write_json($xml_data, $outfile);
        } else {
            print "Unbekannte Dateiformate (xml, json, csv) oder ungültige Kombination: $ext_infile -> $ext_outfile\n";
            exit 2;
        }
    } else {
        print "Fehler beim Extrahieren der Erweiterung.\n";
        exit 2;
    }
} else {
    print "Nutzung: perl convert.pl <input_file> <output_file>\n";
    exit 1;
}
print "Konvertierung erfolgreich\n";